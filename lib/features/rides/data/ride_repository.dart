// T-401 Slice 2 — ride recording persistence core.
//
// The local API the Android GPS service will call later: start a ride,
// append points transactionally, read state and points, stop locally.
// Mirrors ServiceRecordRepository deliberately: one runRiderWrite -> one
// transaction per mutation, typed exceptions, row mapping owned here.
// Finalization (T-403) computes distance + track blob from the retained
// points, bumps the rides counter, and enqueues the finalized-ride push
// plus the metrics push; no GPS, permissions, service, or map code
// anywhere in this path.

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/ride.dart';
import '../domain/ride_computation.dart';

/// Queue entity type for finalized rides. One logical queue entry per
/// ride (T-403): the finalized row plus its compressed blob.
const String _entityTypeRide = 'ride';
const String _entityTypeRiderMetrics = 'rider_metrics';
const String _operationCreate = 'create';
const String _syncStatusPending = 'pending';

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
  RideRepository(this._db, {this.onSyncEnqueued});

  final AppDatabase _db;
  final _uuid = const Uuid();

  /// Called once after a finalization successfully commits, to request
  /// a debounced outbound-sync drain (T-201 D4, trigger 1). Same seam
  /// as the fill-up and service repositories: a plain nullable Dart
  /// callback keeps the repository free of Riverpod, Flutter, and the
  /// sync coordinator.
  final void Function()? onSyncEnqueued;

  /// Starts one recording ride on [bikeId]: exactly one row, UUID v4 id,
  /// status recording, pointCount 0. Throws [RideAlreadyRecordingException]
  /// when another ride is recording, [ArgumentError] on a blank bikeId.
  /// An interrupted ride never blocks a start (it holds no GPS stream);
  /// continuing one is [resumeRide]'s path, not a second start.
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

  /// Track replay (T-404): the ride's retained raw points in sequence
  /// order, read from the points table — never from the compressed
  /// blob. Works in any lifecycle state (recording, interrupted,
  /// finalized): replay is a read, not a state change, so a killed or
  /// still-running session replays exactly what is committed. Pair
  /// with [computeRide] to recompute figures deterministically; the
  /// blob is transport only and is never consulted here. Throws
  /// [RideNotFoundException] for an unknown ride.
  Future<List<RidePoint>> replayRide(String rideId) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    final ride = await (_db.select(
      _db.rides,
    )..where((t) => t.id.equals(rideId))).getSingleOrNull();
    if (ride == null) throw RideNotFoundException(rideId);
    return getRidePoints(rideId);
  }

  /// Local stop with finalization (T-403): recording → finalized with
  /// endedAt, computed distanceKm and compressed trackBlob from the
  /// retained raw points, one ridesLogged increment, and one queued
  /// finalized-ride push (plus the coalesced metrics push). Raw points
  /// stay; nothing deletes or chunks here.
  ///
  /// [ownerUid] is the authenticated rider's Firebase UID, captured
  /// now so the sync worker never has to look it up later; it scopes
  /// the queue entries and the metrics row.
  ///
  /// Throws [RideNotFoundException] for an unknown ride and
  /// [RideNotRecordableException] unless recording (finalising an
  /// interrupted ride is [finalizeInterruptedRide]'s path, not this
  /// one).
  Future<Ride> stopRide(
    String rideId, {
    required String ownerUid,
    DateTime? endedAt,
  }) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    late final Ride result;
    await _db.runRiderWrite(() async {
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
      result = await _db.transaction(
        () => _finalize(
          rideId: rideId,
          bikeId: ride.bikeId,
          ownerUid: ownerUid,
          endedAt: endedAt,
        ),
      );
    });

    // The atomic write committed. Request a debounced drain here —
    // OUTSIDE the rider-write mutex and the transaction — so it fires
    // only on success. One drain request per finalization, no matter
    // how many queue entries the write produced (T-201 D4, trigger 1).
    onSyncEnqueued?.call();
    return result;
  }

  /// All interrupted rides, oldest first. Empty when none awaits the
  /// explicit T-402 resume/finalise/discard choice.
  Future<List<Ride>> getInterruptedRides() async {
    final rows = await (_db.select(_db.rides)
          ..where((t) => t.status.equals(rideStatusInterrupted))
          ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]))
        .get();
    return rows.map(_toRide).toList();
  }

  /// All finalized rides for [bikeId], newest first (most recent on top).
  /// Empty when the bike has no completed rides.
  Future<List<Ride>> getFinalizedRides(String bikeId) async {
    if (bikeId.trim().isEmpty) {
      throw ArgumentError.value(bikeId, 'bikeId', 'Must not be blank.');
    }
    final rows = await (_db.select(_db.rides)
          ..where((t) => t.bikeId.equals(bikeId) & t.status.equals(rideStatusFinalized))
          ..orderBy([(t) => OrderingTerm.desc(t.endedAt)]))
        .get();
    return rows.map(_toRide).toList();
  }

  /// Killed-session recovery scan (T-402): every ride still marked
  /// recording is an orphan — a clean stop always finalizes — so move
  /// them all to interrupted and return what moved. Idempotent: with
  /// no recording rows nothing changes and the result is empty.
  ///
  /// Call ONLY when no recording service is running; otherwise a live
  /// session's ride would be orphaned mid-track. What happens next is
  /// the rider's explicit choice (resume/finalise/discard) — never
  /// automatic here.
  Future<List<Ride>> recoverInterruptedRides() async {
    return _db.runRiderWrite(() async {
      final orphans = await (_db.select(
        _db.rides,
      )..where((t) => t.status.equals(rideStatusRecording))).get();
      if (orphans.isEmpty) return <Ride>[];
      final now = DateTime.now();
      for (final orphan in orphans) {
        await (_db.update(
          _db.rides,
        )..where((t) => t.id.equals(orphan.id))).write(
          RidesCompanion(
            status: const Value(rideStatusInterrupted),
            updatedAt: Value(now),
          ),
        );
      }
      final marked = <Ride>[];
      for (final orphan in orphans) {
        marked.add((await getRide(orphan.id))!);
      }
      return marked;
    });
  }

  /// Resumes an interrupted ride: back to recording so fixes append
  /// again. The sequence continues from the database MAX+1, so every
  /// committed point survives the interruption untouched.
  ///
  /// Throws [RideNotFoundException] for an unknown ride,
  /// [RideNotRecordableException] unless it is interrupted, and
  /// [RideAlreadyRecordingException] when another ride is already
  /// recording (one phone, one GPS stream). An interrupted ride never
  /// blocks [startRide] — it holds no GPS stream — and a fresh start
  /// never resolves it: only this path continues it.
  Future<Ride> resumeRide(String rideId) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    return _db.runRiderWrite(() async {
      final ride = await (_db.select(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).getSingleOrNull();
      if (ride == null) throw RideNotFoundException(rideId);
      if (ride.status != rideStatusInterrupted) {
        throw RideNotRecordableException(
          rideId: rideId,
          status: ride.status,
        );
      }
      final clash = await (_db.select(_db.rides)
            ..where((t) => t.status.equals(rideStatusRecording))
            ..limit(1))
          .getSingleOrNull();
      if (clash != null) {
        throw RideAlreadyRecordingException(clash.id);
      }
      await (_db.update(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).write(
        RidesCompanion(
          status: const Value(rideStatusRecording),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return (await getRide(rideId))!;
    });
  }

  /// Finalises an interrupted ride with the same T-403 computation as
  /// [stopRide]: endedAt is set, status becomes finalized, distanceKm
  /// and trackBlob are computed from the retained points, the rides
  /// counter bumps once, and one finalized-ride push is queued (plus
  /// the coalesced metrics push). Points stay exactly as committed.
  /// This is T-402's path — [stopRide] stays recording-only and keeps
  /// rejecting interrupted rides. Throws [RideNotFoundException] for
  /// an unknown ride and [RideNotRecordableException] unless it is
  /// interrupted.
  Future<Ride> finalizeInterruptedRide(
    String rideId, {
    required String ownerUid,
    DateTime? endedAt,
  }) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    late final Ride result;
    await _db.runRiderWrite(() async {
      final ride = await (_db.select(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).getSingleOrNull();
      if (ride == null) throw RideNotFoundException(rideId);
      if (ride.status != rideStatusInterrupted) {
        throw RideNotRecordableException(
          rideId: rideId,
          status: ride.status,
        );
      }
      result = await _db.transaction(
        () => _finalize(
          rideId: rideId,
          bikeId: ride.bikeId,
          ownerUid: ownerUid,
          endedAt: endedAt,
        ),
      );
    });
    onSyncEnqueued?.call();
    return result;
  }

  /// Shared finalization write set (T-403). Runs inside the caller's
  /// held runRiderWrite section AND inside the caller's transaction —
  /// it opens neither itself and must NEVER acquire the mutex.
  /// Computes distance and the track blob from the retained points in
  /// sequence order, marks the ride finalized, bumps ridesLogged once,
  /// and enqueues the finalized-ride push plus the coalesced metrics
  /// push.
  Future<Ride> _finalize({
    required String rideId,
    required String bikeId,
    required String ownerUid,
    DateTime? endedAt,
  }) async {
    final stoppedAt = endedAt ?? DateTime.now();
    final now = DateTime.now();
    final pointRows = await (_db.select(_db.ridePoints)
          ..where((t) => t.rideId.equals(rideId))
          ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
        .get();
    final computation = computeRide(pointRows.map(_toPoint).toList());

    // 1. Mark finalized with the computed figures.
    await (_db.update(
      _db.rides,
    )..where((t) => t.id.equals(rideId))).write(
      RidesCompanion(
        status: const Value(rideStatusFinalized),
        endedAt: Value(stoppedAt),
        distanceKm: Value(computation.distanceKm),
        trackBlob: Value(computation.trackBlob),
        updatedAt: Value(now),
      ),
    );

    // 2. Enqueue the finalized-ride push: one logical entry per ride.
    await _db.into(_db.syncQueueEntries).insert(
      SyncQueueEntriesCompanion.insert(
        ownerUid: ownerUid,
        entityType: _entityTypeRide,
        entityId: rideId,
        parentPath: 'users/$ownerUid/bikes/$bikeId',
        operation: _operationCreate,
        syncStatus: _syncStatusPending,
        createdAt: now,
      ),
    );

    // 3. Increment the rides counter (T-207 mechanism: same
    //    RiderMetrics row, same upsert, same coalesced entry shape
    //    as fillUpsLogged/servicesLogged — counts only, never
    //    content). Existing counters ride along untouched.
    final existing = await (_db.select(
      _db.riderMetrics,
    )..where((t) => t.ownerUid.equals(ownerUid))).getSingleOrNull();
    final newCount = (existing?.ridesLogged ?? 0) + 1;
    await _db.into(_db.riderMetrics).insertOnConflictUpdate(
      RiderMetricsCompanion.insert(
        ownerUid: ownerUid,
        fillUpsLogged: Value(existing?.fillUpsLogged ?? 0),
        servicesLogged: Value(existing?.servicesLogged ?? 0),
        ridesLogged: Value(newCount),
        updatedAt: now,
      ),
    );

    // 4. Enqueue the rider_metrics push so the counter syncs to
    //    Firestore. Same delete-then-insert coalescing as fill-ups:
    //    only 'pending' rows are coalesced (T-201 D10); a terminal
    //    'failed' metrics entry is preserved untouched.
    await (_db.delete(_db.syncQueueEntries)
          ..where(
            (t) =>
                t.ownerUid.equals(ownerUid) &
                t.entityType.equals(_entityTypeRiderMetrics) &
                t.syncStatus.equals(_syncStatusPending),
          ))
        .go();
    await _db.into(_db.syncQueueEntries).insert(
      SyncQueueEntriesCompanion.insert(
        ownerUid: ownerUid,
        entityType: _entityTypeRiderMetrics,
        entityId: ownerUid,
        parentPath: 'users/$ownerUid',
        operation: _operationCreate,
        syncStatus: _syncStatusPending,
        createdAt: now,
      ),
    );

    return (await getRide(rideId))!;
  }

  /// Discards an interrupted ride: explicit row deletion — points first,
  /// then the ride — never a fourth status. Recording rides are
  /// rejected (discarding would orphan a live GPS session) and so are
  /// finalized ones (history deletion is out of scope). Throws
  /// [RideNotFoundException] for an unknown ride.
  Future<void> discardRide(String rideId) async {
    if (rideId.trim().isEmpty) {
      throw ArgumentError.value(rideId, 'rideId', 'Must not be blank.');
    }
    return _db.runRiderWrite(() async {
      final ride = await (_db.select(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).getSingleOrNull();
      if (ride == null) throw RideNotFoundException(rideId);
      if (ride.status != rideStatusInterrupted) {
        throw RideNotRecordableException(
          rideId: rideId,
          status: ride.status,
        );
      }
      await (_db.delete(
        _db.ridePoints,
      )..where((t) => t.rideId.equals(rideId))).go();
      await (_db.delete(
        _db.rides,
      )..where((t) => t.id.equals(rideId))).go();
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
