// T-101 — the local reference schema.
//
// T-104 later added the one non-reference table here, `unresolved_bike_captures`
// (schema v2). It lives in core rather than in the Maintenance feature for the
// same reason the three reference tables do: this is where the database is
// defined, and core still imports nothing from any feature.
//
// The local database is the source of truth for this app; Firestore is
// transport only (Architecture.md Section 4). This is therefore the primary
// store, not a mirror of the cloud.
//
// Field names, types and nullability follow the canonical schema at
// data-handoff/MainStnd_Firestore_Schema_v1.1.docx, NOT the two rows in
// firestore-seed/seed-data/. Three fields are nullable in the schema while
// being populated in both seeded rows -- Vehicles.variant,
// WarrantyRules.warrantyPeriodMonths and WarrantyRules.paidServiceWindowDays.
// Inferring nullability from the seed data would reject legitimate data on the
// day the real dataset arrives.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../sync/sync_failure.dart';
import 'rider_dirty_state.dart';

export 'rider_dirty_state.dart' show RiderDirtyState;

part 'app_database.g.dart';

/// Generic JSON-text column converter: encodes a Dart value to a JSON string
/// and decodes it back with the same cast the two named converters used before
/// this consolidation. One implementation; the named subclasses below keep
/// every existing Drift declaration and call site unchanged.
class JsonConverter<T> extends TypeConverter<T, String> {
  const JsonConverter();

  @override
  T fromSql(String fromDb) => jsonDecode(fromDb) as T;

  @override
  String toSql(T value) => jsonEncode(value);
}

/// The nested `source` provenance map, held as JSON text.
///
/// Kept as JSON rather than promoted to its own table deliberately:
/// `vehicles.source` carries `sourcePage` as a number while the other two
/// collections carry `sourcePages` as an array, so one shared table would need
/// a column meaning two different things. Nothing queries inside it.
class JsonMapConverter extends JsonConverter<Map<String, dynamic>> {
  const JsonMapConverter();
}

/// The nested arrays -- `serviceSchedule` and `conditions` -- held as JSON
/// text. The repository layer decodes them into domain models (T-102), which
/// is also why the element type stays `dynamic`: `core/` must not import a
/// feature's models.
class JsonListConverter extends JsonConverter<List<dynamic>> {
  const JsonListConverter();
}

/// `vehicles/{vehicleId}` -- the canonical vehicle master.
///
/// Row class is `VehicleRow`, leaving the name `Vehicle` free for the domain
/// model a later ticket adds.
@DataClassName('VehicleRow')
class Vehicles extends Table {
  /// The Firestore document ID itself. Schema v1.1 Section 9 lists a
  /// duplicate `vehicleId` field inside the document as a removed structure,
  /// and seed.js strips `id` before writing for exactly that reason -- so this
  /// is the primary key, never a column alongside one.
  TextColumn get vehicleId => text()();

  TextColumn get brand => text()();
  TextColumn get model => text()();

  /// Nullable per schema v1.1 Section 2, though both seeded rows carry
  /// "Standard".
  TextColumn get variant => text().nullable()();

  TextColumn get category => text()();

  /// Exact displacement in cc, so real rather than integer: 398.63, 199.5.
  RealColumn get engineDisplacement => real()();

  TextColumn get fuelType => text()();
  TextColumn get emissionStandard => text()();
  TextColumn get buildType => text()();
  TextColumn get buildTypeSourceText => text().nullable()();
  TextColumn get generation => text()();

  /// Year of first production. Schema v1.1 types this "number/date"; the seed
  /// data uses a plain year, so integer.
  IntColumn get productionFrom => integer()();

  /// Null for a model still in production.
  IntColumn get productionTo => integer().nullable()();

  TextColumn get market => text()();
  TextColumn get status => text()();
  TextColumn get manufacturerModelCode => text().nullable()();
  TextColumn get verificationStatus => text()();

  /// Provenance, non-nullable now rather than in T-112: that ticket requires
  /// both provenance fields non-nullable in the schema and lands in this same
  /// phase, so adding the columns here avoids a migration inside one week.
  TextColumn get source => text().map(const JsonMapConverter())();

  /// ISO date, e.g. 2026-08-16. Text rather than a timestamp because the value
  /// is date-only in Firestore; a timestamp column would invent a time of day
  /// and a timezone the source never stated.
  TextColumn get lastVerified => text()();

  @override
  Set<Column<Object>> get primaryKey => {vehicleId};
}

/// `serviceIntervalRules/{vehicleId}` -- manufacturer-derived schedules.
/// Read-only to clients in Firestore (`allow write: if false`).
@DataClassName('ServiceIntervalRuleRow')
class ServiceIntervalRules extends Table {
  /// The document ID is the exact vehicleId, not a duplicated field.
  TextColumn get vehicleId => text()();

  /// economy | mid-range | premium. Required, deliberately unlike the four
  /// nullable fields nearby, and NOT relaxed to nullable to make stale data
  /// parse -- fix the data instead.
  ///
  /// No CHECK constraint on the allowed set, on purpose: T-103 exercises its
  /// typed failure against a fixture holding a bad tier such as `medium`, and
  /// a database-level CHECK would reject that row before the parse layer ever
  /// saw it, making the failure path untestable through this database.
  TextColumn get costTier => text()();

  TextColumn get serviceSchedule => text().map(const JsonListConverter())();
  TextColumn get source => text().map(const JsonMapConverter())();
  TextColumn get lastVerified => text()();

  @override
  Set<Column<Object>> get primaryKey => {vehicleId};
}

/// `warrantyRules/{brand}` -- brand-level warranty policy.
@DataClassName('WarrantyRuleRow')
class WarrantyRules extends Table {
  /// The document ID: a brand slug such as `ktm`. Distinct from [brand], the
  /// display form `KTM` -- which is why seed.js keeps `brand` as a real field
  /// here while stripping it from the other two collections. Not duplication.
  TextColumn get brandId => text()();

  TextColumn get brand => text()();

  /// All three of these are nullable per schema v1.1 Section 5, though the two
  /// seeded brands populate months and the paid-service window.
  IntColumn get warrantyPeriodMonths => integer().nullable()();
  IntColumn get warrantyPeriodKm => integer().nullable()();
  IntColumn get paidServiceWindowDays => integer().nullable()();

  TextColumn get disclaimerNote => text()();
  TextColumn get conditions => text().map(const JsonListConverter())();
  TextColumn get source => text().map(const JsonMapConverter())();
  TextColumn get lastVerified => text()();

  @override
  Set<Column<Object>> get primaryKey => {brandId};
}

/// The two capture states. Nothing else is legal: T-104's result type is
/// closed, and `dataIntegrityFailure` never reaches this table at all.
const String captureStatusUnresolved = 'unresolved';
const String captureStatusResolved = 'resolved';

/// The local record of a bike the rider selected legitimately but that the
/// current catalog cannot resolve (T-104 Section 11).
///
/// Local only, and deliberately so: firestore.rules requires a non-empty
/// `vehicleId` on every bike create and freezes it on update, so there is no
/// legal cloud representation for a capture. It never leaves the device.
///
/// The field set is Section 11 plus Section 12's mutations and nothing else.
/// No reference-data version, no hydration watermark, no `lastVerified`
/// provenance -- Section 12 forbids all three, which is also why there is no
/// `capturedAt`: nothing in the ticket reads one.
@DataClassName('UnresolvedBikeCaptureRow')
class UnresolvedBikeCaptures extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Exactly what the rider supplied, preserved even when the catalog has no
  /// such brand or model. Never replaced with null.
  TextColumn get brand => text()();
  TextColumn get model => text()();

  /// The effective, canonical variant -- `Standard` when Section 2's fallback
  /// fired.
  TextColumn get variant => text()();

  /// The rider's original non-Standard variant, set only when the fallback
  /// fired, null otherwise.
  TextColumn get requestedVariant => text().nullable()();

  IntColumn get selectedYear => integer()();

  /// The canonical catalog displacement, or null for "I don't know".
  RealColumn get displacement => real().nullable()();

  TextColumn get status => text()();

  /// Null while unresolved, and the real resolved id afterwards. Never a
  /// fabricated value -- the CHECK below is what makes that a database rule
  /// rather than a convention.
  TextColumn get vehicleId => text().nullable()();

  DateTimeColumn get resolvedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => <String>[
    // Spelled out rather than interpolated from the two consts above:
    // drift_dev can only statically verify a custom constraint given as a
    // constant string literal. The consts stay the repository-side source of
    // truth, and UnresolvedCaptureRepository's positive paths run them against
    // this CHECK on every write -- create() inserts captureStatusUnresolved
    // with a null vehicleId, markResolved() updates to captureStatusResolved
    // with a real one -- so a const that drifted from this literal would fail
    // those writes rather than pass unnoticed.
    "CHECK ((status = 'unresolved' AND vehicle_id IS NULL) OR (status = 'resolved' AND vehicle_id IS NOT NULL))",
  ];
}

// ---------------------------------------------------------------------------
// T-201 tables
// ---------------------------------------------------------------------------

/// Per-rider metrics persisted locally (T-201 Slice 3 / T-207).
///
/// One row per ownerUid. fillUpsLogged is incremented atomically with every
/// successful local FillUp creation (inside the same runRiderWrite transaction).
/// The row is queued for Firestore sync via SyncQueueEntries with
/// entityType = 'rider_metrics' so the cloud reflects the local count.
@DataClassName('RiderMetricsRow')
class RiderMetrics extends Table {
  TextColumn get ownerUid => text()();
  IntColumn get fillUpsLogged => integer().withDefault(const Constant(0))();

  /// Service records created (T-305). Incremented once per local commit
  /// inside the write transaction, exactly like fillUpsLogged (T-207):
  /// never on push, never reset by sync.
  IntColumn get servicesLogged => integer().withDefault(const Constant(0))();

  /// Rides finalized (T-401, T-207 mechanism). Incremented once per local
  /// finalization inside the write transaction, exactly like
  /// servicesLogged: never on push, never reset by sync. The increment
  /// itself lands with the recorder/finalizer slice; this column is the
  /// schema foundation for it.
  IntColumn get ridesLogged => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {ownerUid};
}

/// Local fill-up records — the rider-owned entity table for T-201.
///
/// Identified by a locally generated UUID v4 (D2). The UUID is generated once
/// at creation and never regenerated: it serves as the immutable Firestore
/// document ID for idempotent retries.
///
/// No ownerUid column here (D3a): rider-owned Drift entity tables are
/// single-rider-owned by invariant. ownerUid lives only on SyncQueueEntries.
@DataClassName('FillUpRow')
class FillUps extends Table {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  TextColumn get id => text()();

  /// The bike this fill-up belongs to (T-304 Slice 1, T-304 D1).
  ///
  /// Nullable: rows written before this column existed (schema v6 and
  /// earlier) read back as NULL, which means *unattributed* — never silently
  /// assigned to the active/default bike and never fabricated. Every row
  /// written from v7 on carries the bikeId the repository's create() already
  /// receives as a required parameter. The queue parentPath already carried
  /// the same value; this column makes it readable locally after the queue
  /// row is drained.
  TextColumn get bikeId => text().nullable()();

  /// When the fill-up occurred. Stored as a Drift DateTime (epoch ms).
  DateTimeColumn get timestamp => dateTime()();

  /// Volume added, in litres. British spelling is canonical throughout the
  /// codebase (see FillUp domain model and firestore.rules).
  RealColumn get litres => real()();

  /// Odometer reading in km at the time of the fill-up.
  IntColumn get odometerKm => integer()();

  /// Whether the tank was filled to full. Defaults false (fail-safe: an
  /// unknown state is excluded from km/l arithmetic).
  BoolColumn get isFullTank =>
      boolean().withDefault(const Constant(false))();

  /// T-202: true when the rider recorded that the odometer was reset, rolled
  /// over, or replaced at this fill-up. Non-nullable, defaults false. It is the
  /// only signal separating a legitimate reset (stored, anchors a new odometer
  /// series) from a rejected decreasing reading — mileage is never computed
  /// across the boundary.
  BoolColumn get odometerWasReset =>
      boolean().withDefault(const Constant(false))();

  /// Total cost in Indian Rupees. Null when not recorded.
  RealColumn get costInr => real().nullable()();

  /// OCR confidence score (0.0–1.0). Null for hand-entered fill-ups.
  RealColumn get ocrConfidence => real().nullable()();

  /// Whether the rider manually corrected an OCR suggestion.
  BoolColumn get wasManuallyCorrected =>
      boolean().withDefault(const Constant(false))();

  /// JSON-encoded list of field names the rider corrected.
  TextColumn get correctedFields =>
      text().map(const JsonListConverter()).withDefault(const Constant('[]'))();

  TextColumn get odometerPhotoUrl => text().nullable()();
  TextColumn get pumpMeterPhotoUrl => text().nullable()();
  TextColumn get odometerOcrRawText => text().nullable()();
  TextColumn get pumpMeterOcrRawText => text().nullable()();

  // --- Sync lifecycle fields (T-201) ---

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  BoolColumn get pendingSync =>
      boolean().withDefault(const Constant(true))();

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push. Distinct from the Firestore server timestamp (syncedAt) that the
  /// push worker will record once the row lands.
  DateTimeColumn get updatedAt => dateTime()();

  /// Authoritative backend timestamp (T-301 D301-1). Written ONLY from a
  /// successful BackendSyncWriter response, inside the same transaction
  /// that acknowledges the queue row. Null until the first backend push:
  /// pre-T-301 rows and never-pushed rows have no authoritative time.
  /// Never generated from the device clock; never sent to the backend.
  /// Stored at SQLite second precision like every other dateTime() column;
  /// sub-second ties break by document id at pull time.
  DateTimeColumn get authoritativeUpdatedAt => dateTime().nullable()();

  /// How many push attempts have been made for this row.
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local service records — the rider-owned entity table for T-305.
///
/// Mirrors the FillUps shape deliberately: locally generated UUID v4 (D2)
/// that doubles as the immutable Firestore document ID for idempotent
/// retries, per-bike attribution, and the same sync-lifecycle columns so
/// the existing queue, pull, watermark, and conflict machinery applies
/// unchanged.
///
/// No ownerUid column here (D3a): rider-owned Drift entity tables are
/// single-rider-owned by invariant. ownerUid lives only on SyncQueueEntries.
@DataClassName('ServiceRecordRow')
class ServiceRecords extends Table {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  TextColumn get id => text()();

  /// The bike this service belongs to. Required from v12: every row is
  /// written with the bikeId the repository's create() already receives
  /// as a required parameter. The queue parentPath carries the same
  /// value; this column makes it readable locally after the queue row
  /// is drained.
  TextColumn get bikeId => text()();

  /// Free-text description of what was serviced. Required by
  /// firestore.rules.
  TextColumn get serviceType => text()();

  /// Odometer reading in km at the time of the service.
  IntColumn get odometerKm => integer()();

  /// When the service happened. Stored as a Drift DateTime (epoch ms).
  DateTimeColumn get serviceDate => dateTime()();

  /// Total cost in Indian Rupees. Null when not recorded.
  RealColumn get costInr => real().nullable()();

  /// Which numbered service from the reference schedule this record
  /// fulfills, if known. Null for unscheduled work and older records.
  IntColumn get serviceNumber => integer().nullable()();

  /// Reference-rule maintenance item identifiers serviced (T-305).
  /// JSON-encoded list of strings; empty for unscheduled work.
  TextColumn get maintenanceItems =>
      text().map(const JsonListConverter()).withDefault(const Constant('[]'))();

  /// Workshop or mechanic, free text. Null when not recorded.
  TextColumn get workshop => text().nullable()();

  /// Rider notes, free text. Null when not recorded.
  TextColumn get notes => text().nullable()();

  /// True for scheduled service, false for repair. Null when unknown.
  BoolColumn get isScheduledRepair => boolean().nullable()();

  // --- Sync lifecycle fields (T-201 shape, T-305) ---

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  BoolColumn get pendingSync =>
      boolean().withDefault(const Constant(true))();

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push. Distinct from the authoritative backend timestamp recorded on
  /// push.
  DateTimeColumn get updatedAt => dateTime()();

  /// Authoritative backend timestamp (T-301 D301-1 shape). Written ONLY
  /// from a successful BackendSyncWriter response, inside the same
  /// transaction that acknowledges the queue row. Null until the first
  /// backend push. Never generated from the device clock; never sent to
  /// the backend. Stored at SQLite second precision like every other
  /// dateTime() column; sub-second ties break by document id at pull time.
  DateTimeColumn get authoritativeUpdatedAt => dateTime().nullable()();

  /// How many push attempts have been made for this row.
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local vehicle documents — the rider-owned entity table for T-311
/// (insurance, PUC, registration).
///
/// Mirrors the FillUps/ServiceRecords shape deliberately: locally
/// generated UUID v4 that doubles as the immutable Firestore document
/// ID for idempotent retries, per-bike attribution, and the same
/// sync-lifecycle columns so the existing queue, pull, watermark, and
/// conflict machinery applies unchanged.
///
/// No ownerUid column here (D3a): rider-owned Drift entity tables are
/// single-rider-owned by invariant. ownerUid lives only on SyncQueueEntries.
///
/// Numbers ride exactly as entered (spaces, hyphens, case) — no
/// normalization column exists on purpose.
@DataClassName('DocumentRow')
class RiderDocuments extends Table {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  TextColumn get id => text()();

  /// The bike this document belongs to. Required: every row is written
  /// with the bikeId the repository's create() already receives as a
  /// required parameter.
  TextColumn get bikeId => text()();

  /// `insurance` | `puc` | `registration`. Stored slug; validated on
  /// write by the repository, not by a CHECK (keeps the migration
  /// surface minimal and future types addable without schema work).
  TextColumn get docType => text()();

  /// Document number, exactly as entered. Never normalized.
  TextColumn get docNumber => text()();

  DateTimeColumn get issueDate => dateTime()();
  DateTimeColumn get expiryDate => dateTime()();

  /// Insurance claim number. Null for non-insurance documents.
  TextColumn get claimNumber => text().nullable()();

  /// Insurer or authority, free text. Null when not recorded.
  TextColumn get issuer => text().nullable()();

  /// Photo references, JSON-encoded list. Empty when none.
  TextColumn get photoUrls =>
      text().map(const JsonListConverter()).withDefault(const Constant('[]'))();

  // --- Sync lifecycle fields (T-201 shape) ---

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  BoolColumn get pendingSync =>
      boolean().withDefault(const Constant(true))();

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push.
  DateTimeColumn get updatedAt => dateTime()();

  /// Authoritative backend timestamp. Written ONLY from a successful
  /// BackendSyncWriter response, inside the same transaction that
  /// acknowledges the queue row. Null until the first backend push.
  /// Never generated from the device clock; never sent to the backend.
  DateTimeColumn get authoritativeUpdatedAt => dateTime().nullable()();

  /// How many push attempts have been made for this row.
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The three ride lifecycle states (T-401 Slice 1, owned by T-402's
/// recovery semantics later).
///
/// `recording` = currently being recorded. `interrupted` = the OS killed
/// the session; points are kept and the rider chooses resume/finalise/
/// discard (T-402). `finalized` = stopped and computed (T-403). Discard is
/// explicit row deletion, never a fourth state. Stored slugs, validated by
/// the recorder/finalizer, not by a CHECK (same minimal-migration-surface
/// reason as `RiderDocuments.docType`).
const String rideStatusRecording = 'recording';
const String rideStatusInterrupted = 'interrupted';
const String rideStatusFinalized = 'finalized';

/// Local ride sessions — the rider-owned entity table for T-401.
///
/// Mirrors the FillUps/ServiceRecords shape deliberately: locally
/// generated UUID v4 (D2) that doubles as the immutable Firestore
/// document ID for idempotent retries, required per-bike attribution
/// (T-304 D1 shape: a ride carries a bike identifier like every other
/// owned record), and the same sync-lifecycle columns so the existing
/// queue machinery applies unchanged when T-403 pushes the finalized
/// ride (one logical queue entry per ride).
///
/// No ownerUid column here (D3a): rider-owned Drift entity tables are
/// single-rider-owned by invariant. ownerUid lives only on
/// SyncQueueEntries.
///
/// No speed anywhere in this table or in `RidePoints`: T-401 forbids a
/// speed column (derivable from position and time; storing it doubles
/// row size for a recomputable value).
@DataClassName('RideRow')
class Rides extends Table {
  /// UUID v4 generated locally at creation. Immutable primary key and the
  /// Firestore document ID used for idempotent sync retries.
  TextColumn get id => text()();

  /// The bike this ride belongs to. Required: every row is written with
  /// the bikeId the recorder already holds, like ServiceRecords.
  TextColumn get bikeId => text()();

  /// One of the `rideStatus*` slugs. Starts `recording`; T-402 moves it
  /// to `interrupted` on killed-session recovery; T-403 moves it to
  /// `finalized` on stop.
  TextColumn get status => text()();

  /// When the rider started recording (device clock at start tap).
  DateTimeColumn get startedAt => dateTime()();

  /// When the rider stopped recording. Null while recording or
  /// interrupted; set once at finalization.
  DateTimeColumn get endedAt => dateTime().nullable()();

  /// Computed distance in km (T-403, from retained raw points). Null
  /// until finalization.
  RealColumn get distanceKm => real().nullable()();

  /// Compressed track blob (T-403): base64 of the gzipped JSON point
  /// track, written once at finalization alongside [distanceKm].
  /// Null until finalization. The points table stays the replay
  /// source (T-403 D1); this column is only the pushed transport, so
  /// it is never read back for display or recomputation.
  TextColumn get trackBlob => text().nullable()();

  /// Denormalized point count, maintained in the same transaction as
  /// point inserts. Powers orphan detection and the T-401 point-count
  /// check without counting rows; the points table stays authoritative
  /// and this column must equal its row count.
  IntColumn get pointCount => integer().withDefault(const Constant(0))();

  // --- Sync lifecycle fields (T-201 shape) ---

  /// True until the row has been successfully pushed to Firestore.
  /// New rows start pending; cleared after a confirmed server write.
  BoolColumn get pendingSync =>
      boolean().withDefault(const Constant(true))();

  /// Client-side last-write timestamp. Set at local commit; not updated on
  /// push.
  DateTimeColumn get updatedAt => dateTime()();

  /// Authoritative backend timestamp. Written ONLY from a successful
  /// BackendSyncWriter response, inside the same transaction that
  /// acknowledges the queue row. Null until the first backend push.
  /// Never generated from the device clock; never sent to the backend.
  DateTimeColumn get authoritativeUpdatedAt => dateTime().nullable()();

  /// How many push attempts have been made for this row.
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Raw recorded GPS points — the durable, ordered, local-only track for
/// T-401 (T-403 D1: retained after finalization as the replay/recompute
/// source; T-404 replays from here, never from the compressed blob).
///
/// Points never enter the sync queue: only the finalized ride row (with
/// its compressed blob, T-403) is pushed. No ownerUid (D3a, via the ride),
/// no speed column (T-401), no sync-lifecycle columns.
@DataClassName('RidePointRow')
class RidePoints extends Table {
  /// The ride this point belongs to. Part of the composite primary key
  /// below (no separate auto-increment id: identity IS ride + sequence).
  TextColumn get rideId => text()();

  /// Durable per-ride sequence, 1-based, strictly increasing in
  /// acquisition order, assigned by the recorder when it processes each
  /// fix — never derived from timestamps, which the GPS Spike showed can
  /// arrive out of order across callbacks. Ordering queries use this
  /// column only. The composite PK rejects an accidental duplicate
  /// insert of the same sequence.
  IntColumn get sequence => integer()();

  /// WGS84 position. Required: a fix without coordinates is not a point.
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();

  /// Horizontal accuracy in meters, when the fix provides it.
  RealColumn get accuracyMeters => real().nullable()();

  /// Altitude in meters, when the fix provides it. Feeds T-403's
  /// elevation computation; null never blocks recording.
  RealColumn get altitudeMeters => real().nullable()();

  /// Fix time from the location provider (GPS time). May be out of order
  /// across callbacks, so it is diagnostic/carried data — never the
  /// ordering key. Kept (not collapsed into one timestamp) because the
  /// Spike's failure mode was using the callback timestamp AS the trace
  /// timestamp; both are stored so provider/callback skew stays visible.
  DateTimeColumn get providerTimestamp => dateTime()();

  /// Local device-clock time the recorder processed this fix. Monotonic
  /// within a run; the second half of the timing record.
  DateTimeColumn get observedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {rideId, sequence};
}

/// Reminder settings per rider (T-315).
///
/// One row per ownerUid (PK). Defaults match the locked lead times
/// (service 7d, insurance/PUC 30d, coverage immediate); all categories
/// enabled unless the rider changes them. Rider-scoped, so sign-out
/// wipes them with all other rider data.
class ReminderSettings extends Table {
  TextColumn get ownerUid => text()();
  BoolColumn get serviceEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get serviceLeadDays => integer().withDefault(const Constant(7))();
  BoolColumn get insuranceEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get insuranceLeadDays =>
      integer().withDefault(const Constant(30))();
  BoolColumn get pucEnabled => boolean().withDefault(const Constant(true))();
  IntColumn get pucLeadDays => integer().withDefault(const Constant(30))();
  BoolColumn get coverageEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get coverageLeadDays => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {ownerUid};
}

/// Persisted snapshot of desired scheduled reminders (T-315).
///
/// Written by every foreground reconciliation; read by the boot receiver
/// to re-register schedules without recomputing (bike enumeration needs
/// providers the headless isolate does not have). Rows are the exact
/// payloads handed to the notification plugin.
@DataClassName('ScheduledReminderRow')
class ReminderScheduled extends Table {
  /// Deterministic id (`svc|doc|cov:...`, see reminder IDs).
  TextColumn get id => text()();
  TextColumn get ownerUid => text()();
  TextColumn get category => text()();
  IntColumn get fireAtMillis => integer()();
  TextColumn get title => text()();
  TextColumn get body => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Fire-once memory for past-due and coverage triggers (T-315).
///
/// A past-due desired reminder fires immediately once, then its id
/// lands here so later reconciles do not re-fire it while it stays
/// overdue. Coverage ids land here after their single fire. Rows die
/// with sign-out like all rider state.
@DataClassName('ReminderDeliveryRow')
class ReminderDeliveries extends Table {
  TextColumn get id => text()();
  IntColumn get firedAtMillis => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Per-bike pull cursor (T-301 Slice 3).
///
/// One row per pull scope, identified deterministically as
/// `fillUps/{ownerUid}/{bikeId}` so one bike's cursor can never be reused
/// for another bike. Stores the LAST SUCCESSFULLY COMMITTED cursor only:
/// the watermark advances inside the same transaction that commits the
/// page, never after the fetch. Survives restarts; wiped on sign-out with
/// all other rider data.
class SyncWatermarks extends Table {
  /// Deterministic scope identity, e.g. `fillUps/uid-1/bike-1`. Primary key.
  TextColumn get scope => text()();

  /// Redundant owner/bike columns for readable queries; the scope string
  /// remains the identity.
  TextColumn get ownerUid => text()();
  TextColumn get bikeId => text()();

  /// Last committed stamped cursor, epoch millis. Null while the stamped
  /// phase has never committed (fresh scope, or legacy-only history).
  IntColumn get lastTsMillis => integer().nullable()();

  /// Document id of the last committed row (tie-breaker; timestamps alone
  /// are not unique, and Drift persists seconds only). Null with a null
  /// [lastTsMillis].
  TextColumn get lastDocId => text().nullable()();

  /// Whether the legacy (null-timestamp) sweep has been fully drained at
  /// least once. After that, each run performs only a bounded head-check
  /// for skew-window stragglers instead of a full rescan.
  BoolColumn get legacyDone => boolean().withDefault(const Constant(false))();

  /// Local bookkeeping: last time this row was written.
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {scope};
}

/// Preserved losing local edits (T-301 Slice 3, D301-3).
///
/// When pull's last-write-wins replaces a locally-pending canonical row
/// with a newer remote version, the full losing local state lands here
/// BEFORE the replacement — visible and recoverable, never silently
/// discarded. One visible loser per entity: the (entityType, entityId)
/// unique identity makes repeated pulls idempotent (upsert, not append).
/// Populated by pull only; the backend never writes here. Wiped on
/// sign-out with all other rider data; unresolved rows block sign-out
/// like any other unbacked-up rider edit.
class SyncConflicts extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get entityType => text()();
  TextColumn get entityId => text()();

  /// JSON map of the complete losing local entity (see FillUp.toMap).
  TextColumn get loserPayload => text()();

  /// The loser's device-clock updatedAt at capture time.
  DateTimeColumn get loserUpdatedAt => dateTime()();

  /// The winner's authoritative updatedAt; null when the winner is a
  /// legacy (epoch) version.
  DateTimeColumn get winnerUpdatedAt => dateTime().nullable()();

  /// Local capture time.
  DateTimeColumn get capturedAt => dateTime()();

  /// Why the loser lost. Currently always `remote-newer`; a fixed string,
  /// never a parsed message.
  TextColumn get reason => text()();

  /// Recovery state. False until the rider resolves it elsewhere.
  BoolColumn get resolved => boolean().withDefault(const Constant(false))();
  DateTimeColumn get resolvedAt => dateTime().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {entityType, entityId},
      ];
}

/// Generic outbound sync queue (D1).
///
/// One row per pending Firestore write. Entity reconstruction, not payload
/// snapshots: the push worker re-reads the entity from its own table when
/// processing a queue entry. This is why there is no `payload` column.
///
/// ownerUid is captured from the authenticated rider at entity-creation time
/// and is immutable. It is set here (not on the entity table) because D3a
/// settles that rider-owned entity rows do not carry ownerUid.
@DataClassName('SyncQueueEntryRow')
class SyncQueueEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The authenticated rider's Firebase UID, captured at creation. Immutable:
  /// never replaced with the current Firebase auth UID during processing.
  TextColumn get ownerUid => text()();

  /// The type of entity this entry refers to, e.g. 'fill_up'.
  TextColumn get entityType => text()();

  /// The UUID v4 of the entity row (e.g. the FillUp.id). Used by the push
  /// worker to read the entity back for reconstruction.
  TextColumn get entityId => text()();

  /// Firestore parent path for the document write,
  /// e.g. 'users/{uid}/bikes/{bikeId}'.
  TextColumn get parentPath => text()();

  /// The Firestore operation: 'create', 'update', or 'delete'.
  TextColumn get operation => text()();

  /// Current sync status: 'pending' (retrying) or 'failed' (terminal). T-203
  /// D6: the processor only ever selects 'pending'; 'failed' is terminal and
  /// never auto-retried.
  TextColumn get syncStatus => text()();

  /// How many push attempts have been made.
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  /// The typed, terminal failure classification (T-203 D2). Null while the
  /// entry is pending/retrying; set only when a permanent rejection moves the
  /// row to 'failed'. Stored as the enum's name via textEnum so reordering the
  /// enum is safe. Deliberately distinct from [errorReason]: this is the typed
  /// state permanence is read from, never a parsed string.
  TextColumn get failureCode =>
      textEnum<SyncFailureCode>().nullable()();

  /// Raw server/exception diagnostic text. Null while the entry is only
  /// pending and has never been attempted. Holds the underlying error for the
  /// log; the rider-facing message is derived from [failureCode], not this.
  TextColumn get errorReason => text().nullable()();

  /// When this queue entry was created (local time).
  DateTimeColumn get createdAt => dateTime()();

  /// When the last push attempt was made. Null until the first attempt.
  DateTimeColumn get lastAttemptedAt => dateTime().nullable()();
}

// ---------------------------------------------------------------------------
// D3b write-barrier mutex (T-201 Slice 2)
// ---------------------------------------------------------------------------

/// A minimal non-reentrant async mutex.
///
/// Hand-rolled per the locked D3b decision (Step 6): no external dependency,
/// privately owned by [AppDatabase]. Dart is single-threaded so the `_locked`
/// flag cannot race; it is set synchronously before the first await and cleared
/// synchronously after the last one, giving FIFO serial behaviour across callers
/// that chain onto `_tail`.
class _RiderWriteMutex {
  bool _locked = false;
  Future<void> _tail = Future<void>.value();

  /// Acquires the mutex, runs [action], releases the mutex, and returns the
  /// result. Errors from [action] propagate to the caller and the mutex is
  /// released regardless.
  ///
  /// Non-reentrant: if the caller is already inside an acquisition (i.e.
  /// [action] calls [protect] again) the inner call will deadlock. This is a
  /// programming error; the locked D3b contract (point 9) forbids it.
  Future<T> protect<T>(Future<T> Function() action) {
    // Chain the new acquisition onto the current tail so callers are serialized
    // in arrival order (FIFO). The completer bridges the previous chain link to
    // the new one so the tail never permanently holds a reference to the action.
    final completer = Completer<void>();
    final next = _tail.then((_) async {
      _locked = true;
      try {
        return await action();
      } finally {
        _locked = false;
        completer.complete();
      }
    });
    _tail = completer.future;
    return next;
  }

  /// True while an acquisition is executing.
  bool get isLocked => _locked;
}

@DriftDatabase(
  tables: [
    Vehicles,
    ServiceIntervalRules,
    WarrantyRules,
    UnresolvedBikeCaptures,
    FillUps,
    SyncQueueEntries,
    RiderMetrics,
    SyncWatermarks,
    SyncConflicts,
    ServiceRecords,
    RiderDocuments,
    Rides,
    RidePoints,
    ReminderSettings,
    ReminderScheduled,
    ReminderDeliveries,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Takes its executor so tests can hand it a temporary file and the app can
  /// hand it the real one.
  AppDatabase(super.e);

  /// The app's database: a file in the platform's documents directory.
  AppDatabase.forApp() : super(driftDatabase(name: 'mainstnd'));

  /// v2 adds `unresolved_bike_captures` (T-104). The three reference tables
  /// are untouched by that step. v3 adds `fill_ups` and `sync_queue_entries`
  /// (T-201 Slice 1). v4 adds `rider_metrics` (T-201 Slice 3 / T-207).
  /// v5 adds `fill_ups.odometer_was_reset` (T-202).
  /// v6 adds `sync_queue_entries.failure_code` (T-203).
  /// v7 adds `fill_ups.bike_id`, nullable (T-304 Slice 1, T-304 D1).
  /// v11 drops the removed auth-halt marker table. Devices that
  /// never reached v10 never created it, so only v10 databases drop it.
  /// v12 adds `service_records` and `rider_metrics.services_logged`
  /// (T-305). Neither existed before, so every device below v12 creates
  /// the table and the column.
  /// v13 adds `rider_documents` (T-311). It never existed before, so
  /// every device below v13 creates it.
  /// v14 adds the T-315 reminder tables (`reminder_settings`,
  /// `reminder_scheduled`, `reminder_deliveries`). None existed before,
  /// so every device below v14 creates all three.
  /// v15 adds the T-401 ride tables (`rides`, `ride_points`) and the
  /// `rider_metrics.rides_logged` counter. None existed before, so every
  /// device below v15 creates both tables; the counter column follows
  /// the guarded historical pattern (T-202 duplicate-column lesson):
  /// riderMetrics itself is created at v4 with the full current schema,
  /// so only a device that stopped at v4..v14 — which has the table but
  /// not the column — needs the add.
  /// v16 adds the T-403 `rides.track_blob` column. The table is created
  /// at v15 with the full current schema, so only a device that
  /// stopped at v15 needs the add (same guarded pattern).
  @override
  int get schemaVersion => 16;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // Guarded steps, one per version, and no trailing throw. An installed
      // app upgrades through this path and never through onCreate, so every
      // future version adds its own `if (from < n)` step here rather than
      // editing the table definitions alone -- a silent no-op would ship a
      // stale schema to exactly the devices that already have data.
      if (from < 2) {
        await m.createTable(unresolvedBikeCaptures);
      }
      if (from < 3) {
        await m.createTable(fillUps);
        await m.createTable(syncQueueEntries);
      }
      if (from < 4) {
        await m.createTable(riderMetrics);
      }
      if (from >= 3 && from < 5) {
        await m.addColumn(fillUps, fillUps.odometerWasReset);
      }
      // sync_queue_entries was created at v3 with the full current schema, so
      // a device that arrived before v3 already has failure_code and must NOT
      // re-add it. Only a device that stopped at v3/v4/v5 — which has the
      // table but not the column — needs this step. Same guarded historical
      // pattern as the v5 odometer_was_reset step above (T-202 duplicate-column
      // lesson).
      if (from >= 3 && from < 6) {
        await m.addColumn(syncQueueEntries, syncQueueEntries.failureCode);
      }
      // Same guarded historical pattern as the two steps above: fill_ups was
      // created at v3 with the full current schema, so only a device that
      // stopped at v3/v4/v5/v6 — which has the table but not the column —
      // needs this step (T-304 Slice 1, T-304 D1).
      if (from >= 3 && from < 7) {
        await m.addColumn(fillUps, fillUps.bikeId);
      }
      // Same guarded historical pattern: only a device that stopped before
      // v8 lacks the column (T-301 Slice 2, D301-1).
      if (from >= 3 && from < 8) {
        await m.addColumn(fillUps, fillUps.authoritativeUpdatedAt);
      }
      // v9 adds the T-301 pull tables. Neither existed before, so every
      // device below v9 creates both.
      if (from < 9) {
        await m.createTable(syncWatermarks);
        await m.createTable(syncConflicts);
      }
      // v11 drops the removed auth-halt marker table. Only a device
      // that stopped at v10 ever created it; older devices never had it.
      if (from == 10) {
        await m.deleteTable('auth_halt_markers');
      }
      // v12 adds the T-305 service-records table and the services-logged
      // counter column. The table never existed before, so every device
      // below v12 creates it. The counter column follows the guarded
      // historical pattern (T-202 duplicate-column lesson): riderMetrics
      // itself is created at v4 with the full current schema, so only a
      // device that stopped at v4..v11 — which has the table but not the
      // column — needs the add.
      if (from < 12) {
        await m.createTable(serviceRecords);
      }
      if (from >= 4 && from < 12) {
        await m.addColumn(riderMetrics, riderMetrics.servicesLogged);
      }
      // v13 adds the T-311 rider-documents table. It never existed
      // before, so every device below v13 creates it.
      if (from < 13) {
        await m.createTable(riderDocuments);
      }
      // v14 adds the T-315 reminder tables. None existed before, so
      // every device below v14 creates all three.
      if (from < 14) {
        await m.createTable(reminderSettings);
        await m.createTable(reminderScheduled);
        await m.createTable(reminderDeliveries);
      }
      // v15 adds the T-401 ride tables and the rides-logged counter
      // column. The tables never existed before, so every device below
      // v15 creates both. The counter follows the guarded historical
      // pattern: only a device that stopped at v4..v14 needs the add.
      if (from < 15) {
        await m.createTable(rides);
        await m.createTable(ridePoints);
      }
      if (from >= 4 && from < 15) {
        await m.addColumn(riderMetrics, riderMetrics.ridesLogged);
      }
      // v16 adds the T-403 compressed track blob column on `rides`.
      // The table itself is created at v15 with the full current
      // schema, so only a device that stopped at v15 — which has the
      // table but not the column — needs this step (same guarded
      // historical pattern as above).
      if (from >= 15 && from < 16) {
        await m.addColumn(rides, rides.trackBlob);
      }
    },
  );

  // -------------------------------------------------------------------------
  // D3b write barrier (T-201 Slice 2)
  // -------------------------------------------------------------------------

  /// The single, app-scoped, non-reentrant mutex that guards every rider-owned
  /// local write and the complete account-transition sequence.
  ///
  /// Private: callers use [runRiderWrite] -- they never touch the mutex directly.
  final _RiderWriteMutex _riderWriteMutex = _RiderWriteMutex();

  /// Executes [action] inside the single rider-write critical section.
  ///
  /// All rider-owned Drift mutations and the account-transition sequence
  /// (dirty-check -> wipe -> Firebase sign-out) must execute through this entry
  /// point. This is the ONLY acquisition site (D3b point 9).
  ///
  /// Contract (D3b paragraph 3):
  /// - Serializes all callers in arrival order.
  /// - Returns the value produced by [action].
  /// - Propagates any exception thrown by [action] unchanged.
  /// - Releases the mutex on success and on exception.
  /// - Does NOT open a Drift transaction; [action] may open its own.
  /// - Non-reentrant: [action] must never call [runRiderWrite] again.
  Future<T> runRiderWrite<T>(Future<T> Function() action) =>
      _riderWriteMutex.protect(action);

  /// Atomically clears every rider-owned Drift table.
  ///
  /// This is a lower-level worker -- it ASSUMES the caller already holds the
  /// rider-write mutex via [runRiderWrite]. It must NEVER be called outside a
  /// [runRiderWrite] callback (D3b point 4).
  ///
  /// Reference tables (Vehicles, ServiceIntervalRules, WarrantyRules) are NOT
  /// touched.
  ///
  /// Wipes the signing-out rider's local data, preserving everything that
  /// must survive them.
  ///
  /// [ownerUid] scopes the wipe to the session being closed. Order matters:
  /// the session's own queue rows go first, so entity tables below can tell
  /// referenced survivors apart from wipeable rows:
  /// - queue, metrics, and watermark rows of OTHER riders survive untouched
  ///   (orphan preservation: their drains run under their own session, and
  ///   deleting them here would silently discard unbacked-up records);
  /// - entity rows referenced by ANY surviving queue entry survive with
  ///   them, so a preserved entry never dangles over a deleted row;
  /// - everything else wipes exactly as before (the sign-out guard only
  ///   reaches this method when the session's own data is clean, and
  ///   reference tables were never rider data).
  ///
  /// When a future ticket adds a new rider-owned table it must also add a
  /// delete call here -- this method is the canonical list of rider data.
  /// If that table carries an owner, scope by [ownerUid]; if it is
  /// queue-referenced like the entity tables below, exclude surviving
  /// references the same way.
  Future<void> clearRiderData({required String ownerUid}) =>
      transaction(() async {
        await (delete(syncQueueEntries)
              ..where((t) => t.ownerUid.equals(ownerUid)))
            .go();
        await (delete(riderMetrics)
              ..where((t) => t.ownerUid.equals(ownerUid)))
            .go();
        await (delete(syncWatermarks)
              ..where((t) => t.ownerUid.equals(ownerUid)))
            .go();
        await delete(unresolvedBikeCaptures).go();
        await (delete(fillUps)
              ..where(
                (t) => t.id.isNotInQuery(_queuedEntityIds('fill_up')),
              ))
            .go();
        await (delete(serviceRecords)
              ..where(
                (t) => t.id.isNotInQuery(_queuedEntityIds('service_record')),
              ))
            .go();
        await (delete(riderDocuments)
              ..where(
                (t) => t.id.isNotInQuery(_queuedEntityIds('document')),
              ))
            .go();
        await (delete(rides)
              ..where(
                (t) => t.id.isNotInQuery(_queuedEntityIds('ride')),
              ))
            .go();
        await (delete(ridePoints)
              ..where(
                (t) => t.rideId.isNotInQuery(_queuedEntityIds('ride')),
              ))
            .go();
        await (delete(syncConflicts)
              ..where(
                (t) => t.entityId.isNotInQuery(_queuedEntityIdsAny()),
              ))
            .go();
        await delete(reminderSettings).go();
        await delete(reminderScheduled).go();
        await delete(reminderDeliveries).go();
      });

  /// IDs with a surviving queue entry for one entity type. Empty when
  /// nothing survives, in which case the caller's NOT IN matches every
  /// row and the wipe behaves exactly as before.
  JoinedSelectStatement<$SyncQueueEntriesTable, SyncQueueEntryRow>
  _queuedEntityIds(String entityType) {
    final query = selectOnly(syncQueueEntries)
      ..addColumns([syncQueueEntries.entityId])
      ..where(
        Expression.and([
          syncQueueEntries.entityType.equals(entityType),
        ]),
      );
    return query;
  }

  /// IDs with a surviving queue entry of any entity type, for tables
  /// (like conflicts) whose rows name an entity without naming its type.
  JoinedSelectStatement<$SyncQueueEntriesTable, SyncQueueEntryRow>
  _queuedEntityIdsAny() {
    final query = selectOnly(syncQueueEntries)
      ..addColumns([syncQueueEntries.entityId]);
    return query;
  }

  /// Counts rider-owned rows that have not been confirmed backed up (T-110
  /// Phase 2). This is the predicate [clearRiderData] is gated on: it lives
  /// beside the wipe deliberately, so the "what is rider data" list and the
  /// "what would be destroyed" list cannot drift apart.
  ///
  /// Non-acquiring, exactly like [clearRiderData]: it is a gating read that
  /// runs inside the caller's held [runRiderWrite] section (D3b point 8) and
  /// must NEVER acquire the mutex itself.
  ///
  /// [ownerUid] scopes the queue, which is the only rider-owned table carrying
  /// an owner (D3a). The entity tables are single-rider-owned by invariant, so
  /// another rider's rows cannot be present to be miscounted.
  ///
  /// riderMetrics has no dirty column of its own: an unsynced counter is
  /// represented by its queue entry, so a surviving metrics row after a
  /// successful push is clean and must not block sign-out forever.
  Future<RiderDirtyState> dirtyRiderData(String ownerUid) async {
    final captures = await (select(unresolvedBikeCaptures)
          ..where((t) => t.status.equals(captureStatusUnresolved)))
        .get();
    final fills = await (select(fillUps)
          ..where((t) => t.pendingSync.equals(true)))
        .get();
    final rideRows = await (select(rides)
          ..where((t) => t.pendingSync.equals(true)))
        .get();
    final queued = await (select(syncQueueEntries)
          ..where((t) => t.ownerUid.equals(ownerUid)))
        .get();
    // An unrecovered losing edit exists nowhere but this device (the
    // canonical row was replaced, the queue row for the old edit is gone),
    // so it blocks sign-out exactly like other unbacked-up rider data.
    final conflicts = await (select(syncConflicts)
          ..where((t) => t.resolved.equals(false)))
        .get();
    return RiderDirtyState(
      unresolvedCaptures: captures.length,
      pendingFillUps: fills.length,
      pendingRides: rideRows.length,
      queuedWrites: queued.length,
      unresolvedConflicts: conflicts.length,
    );
  }
}
