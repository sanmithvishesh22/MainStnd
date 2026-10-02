// T-401 Slice 2 — ride domain models.
//
// Plain immutable carriers over the Slice 1 Drift rows, following the
// ServiceRecord shape: const constructor, no database or Firebase
// imports, row mapping owned by the repository. No speed anywhere
// (T-401 forbids the column); no sync fields (display-irrelevant,
// exactly like ServiceRecord omits them).

/// Lifecycle state of a ride (T-401 Slice 1, T-402 recovery later).
///
/// The enum value names are the canonical stored representation
/// (`RideStatus.recording.name == 'recording'`), so there is no mapping
/// table to drift from the `rideStatus*` column constants — the same
/// trick as `BikeStatus` (T-304 D6).
enum RideStatus { recording, interrupted, finalized }

/// A ride session: one manual recording against one bike.
class Ride {
  const Ride({
    required this.id,
    required this.bikeId,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.distanceKm,
    this.pointCount = 0,
  });

  /// Locally generated UUID v4 (D2): immutable primary key and the
  /// future Firestore document ID.
  final String id;

  /// The bike this ride belongs to. Required from creation (T-304 D1
  /// shape: a ride carries a bike identifier like every owned record).
  final String bikeId;

  final RideStatus status;

  /// When the rider started recording (device clock at start).
  final DateTime startedAt;

  /// When the rider stopped recording. Null until finalization.
  final DateTime? endedAt;

  /// Computed distance in km (T-403). Null until finalization.
  final double? distanceKm;

  /// Denormalized point count, maintained atomically with inserts.
  /// The points table stays authoritative.
  final int pointCount;
}

/// One raw recorded GPS point: the durable, ordered, local-only track.
///
/// Identity is (`rideId`, `sequence`) — see the Slice 1 schema. Ordering
/// queries use `sequence` only, never timestamps.
class RidePoint {
  const RidePoint({
    required this.rideId,
    required this.sequence,
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.altitudeMeters,
    required this.providerTimestamp,
    required this.observedAt,
  });

  final String rideId;

  /// 1-based, strictly increasing acquisition order. Assigned by the
  /// repository from the database, never from timestamps.
  final int sequence;

  /// WGS84 position. Always present: a fix without coordinates is not
  /// a point.
  final double latitude;
  final double longitude;

  /// Horizontal accuracy in meters, when the fix provides it.
  final double? accuracyMeters;

  /// Altitude in meters, when the fix provides it. Feeds T-403's
  /// elevation computation; null never blocks recording.
  final double? altitudeMeters;

  /// Fix time from the location provider (GPS time). Diagnostic and
  /// carried data — never the ordering key, since provider timestamps
  /// can arrive out of order across callbacks.
  final DateTime providerTimestamp;

  /// Local device-clock time the fix was processed. Monotonic within
  /// a run; the second half of the timing record.
  final DateTime observedAt;
}
