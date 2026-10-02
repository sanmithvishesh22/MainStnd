// T-401 Slice 2 — ride recording persistence core.
//
// The local API the Android GPS service will call later: start a ride,
// append points transactionally, read state and points, stop locally.
// Mirrors ServiceRecordRepository deliberately: one runRiderWrite -> one
// transaction per mutation, typed exceptions, row mapping owned here.
// No sync enqueue, no counter increment, no compression (later slices);
// no GPS, permissions, service, or map code anywhere in this path.

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/ride.dart';

/// Thrown when an operation names a ride id with no row.
class RideNotFoundException implements Exception {
  const RideNotFoundException(this.rideId);

  final String rideId;

  @override
  String toString() =>
      'RideNotFoundException: no ride with id $rideId.';
}

/// Thrown when an operation requires a recording ride but the ride is in
/// another state (append to a finalized/interrupted ride, stopping a
/// non-recording ride). Carries the actual status so the caller can
/// distinguish "already stopped" from "never recordable".
class RideNotRecordableException implements Exception {
  const RideNotRecordableException({
    required this.rideId,
    required this.status,
  });

  final String rideId;
  final String status;

  @override
  String toString() =>
      'RideNotRecordableException: ride $rideId is $status, not recording.';
}

/// Thrown by [startRide] while another ride is still recording. One
/// phone holds one GPS stream, so one recording ride exists at a time;
/// continuing an interrupted ride is T-402's resume path, not a second
/// start. Carries the blocking ride's id.
class RideAlreadyRecordingException implements Exception {
  const RideAlreadyRecordingException(this.existingRideId);

  final String existingRideId;

  @override
  String toString() =>
      'RideAlreadyRecordingException: ride $existingRideId is already recording.';
}

class RideRepository {
  RideRepository(this._db);

  final AppDatabase _db;
  final _uuid = const Uuid();

  /// Starts one recording ride on [bikeId]: exactly one row, UUID v4 id,
  /// status recording, pointCount 0. Throws [RideAlreadyRecordingException]
  /// when another ride is recording, [ArgumentError] on a blank bikeId.
  /// Manual start only — no automatic start exists anywhere.
  Future<Ride> startRide({
    required String bikeId,
    DateTime? startedAt,
  }) async {
    if (bikeId.trim().isEmpty) {
      throw ArgumentError.value(bikeId, 'bikeId', 'Must not be blank.');
    }
    return _db.runRiderWrite(() async {
      final blocking = await (_db.select(_db.rides)
            ..where((t) => t.status.equals(rideStatusRecording))
            ..limit(1))
          .getSingleOrNull();
      if (blocking != null) {
        throw RideAlreadyRecordingException(blocking.id);
      }
      final now = startedAt ?? DateTime.now();
      final id = _uuid.v4();
      await _db.into(_db.rides).insert(
        RidesCompanion.insert(
          id: id,
          bikeId: bikeId,
          status: rideStatusRecording,
          startedAt: now,
          updatedAt: now,
        ),
      );
      return _toRide((await (_db.select(
        _db.rides,
      )..where((t) => t.id.equals(id))).getSingle()));
    });
  }

  /// The currently recording ride, or null when none exists. An
  /// interrupted ride is NOT active — it waits on T-402's explicit
  /// resume/finalise/discard choice.
  Future<Ride?> getActiveRide() async {
    final row =
        await (_db.select(_db.rides)
              ..where((t) => t.status.equals(rideStatusRecording))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toRide(row);
  }

  /// One ride by id, or null when it does not exist.
  Future<Ride?> getRide(String rideId) async {
    final row = await (_db.select(
      _db.rides,
    )..where((t) => t.id.equals(rideId))).getSingleOrNull();
    return row == null ? null : _toRide(row);
  }

  /// Appends one point to a recording ride and bumps its pointCount in
  /// the same transaction: both commit or neither does.
  ///
  /// The sequence is `MAX(sequence) + 1` read inside the transaction
  /// (first point is 1), so it survives recorder restarts — the
  /// database stays the source of truth and no in-memory counter
  /// exists. runRiderWrite serializes all rider writes, so the
  /// read-compute-insert cannot race; the composite primary key still
  /// rejects a duplicate as a backstop.
  ///
  /// Throws [RideNotFoundException] for an unknown ride,
  /// [RideNotRecordableException] unless it is recording, and
  /// [ArgumentError] for blank ids or out-of-range coordinates.
  Future<RidePoint> appendPoint({
    required String rideId,
    required double latitude,
    required double longitude,
    double? accuracyMeters,
    double? altitudeMeters,
    required DateTime providerTimestamp,
    DateTime? observedAt,
  }) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    _requireCoordinates(latitude, longitude);
    return _db.runRiderWrite(() async {
      return _db.transaction(() async {
        final ride = await (_db.select(
          _db.rides,
        )..where((t) => t.id.equals(rideId))).getSingleOrNull();
        if (ride == null) throw RideNotFoundException(rideId);
        if (ride.status != rideStatusRecording) {
          throw RideNotRecordableException(
            rideId: rideId,
            status: ride.status,
          );
        }
        final maxRow = await (_db.selectOnly(_db.ridePoints)
              ..addColumns([_db.ridePoints.sequence.max()])
              ..where(_db.ridePoints.rideId.equals(rideId)))
            .getSingle();
        final next = (maxRow.read(_db.ridePoints.sequence.max()) ?? 0) + 1;
        final seenAt = observedAt ?? DateTime.now();
        await _db.into(_db.ridePoints).insert(
          RidePointsCompanion.insert(
            rideId: rideId,
            sequence: next,
            latitude: latitude,
            longitude: longitude,
            accuracyMeters: Value(accuracyMeters),
            altitudeMeters: Value(altitudeMeters),
            providerTimestamp: providerTimestamp,
            observedAt: seenAt,
          ),
        );
        await (_db.update(
          _db.rides,
        )..where((t) => t.id.equals(rideId))).write(
          RidesCompanion(
            pointCount: Value(next),
            updatedAt: Value(DateTime.now()),
          ),
        );
        return RidePoint(
          rideId: rideId,
          sequence: next,
          latitude: latitude,
          longitude: longitude,
          accuracyMeters: accuracyMeters,
          altitudeMeters: altitudeMeters,
          providerTimestamp: providerTimestamp,
          observedAt: seenAt,
        );
      });
    });
  }

  /// Every stored point for a ride in deterministic sequence order.
  /// Ordered by sequence only — never by either timestamp.
  Future<List<RidePoint>> getRidePoints(String rideId) async {
    final rows = await (_db.select(_db.ridePoints)
          ..where((t) => t.rideId.equals(rideId))
          ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
        .get();
    return rows.map(_toPoint).toList();
  }

  /// Local stop only: recording → finalized with endedAt. Raw points
  /// stay; nothing compresses, enqueues, chunks, deletes, or counts
  /// here — those are later slices. Throws [RideNotFoundException] for
  /// an unknown ride and [RideNotRecordableException] unless recording
  /// (finalising an interrupted ride is T-402's path, not this one).
  Future<Ride> stopRide(String rideId, {DateTime? endedAt}) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    return _db.runRiderWrite(() async {
      final ride = await (_db.select(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).getSingleOrNull();
      if (ride == null) throw RideNotFoundException(rideId);
      if (ride.status != rideStatusRecording) {
        throw RideNotRecordableException(
          rideId: rideId,
          status: ride.status,
        );
      }
      final stoppedAt = endedAt ?? DateTime.now();
      await (_db.update(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).write(
        RidesCompanion(
          status: const Value(rideStatusFinalized),
          endedAt: Value(stoppedAt),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return (await getRide(rideId))!;
    });
  }

  void _requireCoordinates(double latitude, double longitude) {
    if (latitude.isNaN ||
        longitude.isNaN ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError.value(
        '($latitude, $longitude)',
        'coordinates',
        'Must be finite WGS84 degrees.',
      );
    }
  }

  Ride _toRide(RideRow row) => Ride(
    id: row.id,
    bikeId: row.bikeId,
    status: RideStatus.values.byName(row.status),
    startedAt: row.startedAt,
    endedAt: row.endedAt,
    distanceKm: row.distanceKm,
    pointCount: row.pointCount,
  );

  RidePoint _toPoint(RidePointRow row) => RidePoint(
    rideId: row.rideId,
    sequence: row.sequence,
    latitude: row.latitude,
    longitude: row.longitude,
    accuracyMeters: row.accuracyMeters,
    altitudeMeters: row.altitudeMeters,
    providerTimestamp: row.providerTimestamp,
    observedAt: row.observedAt,
  );
}
