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

/// Durable per-owner auth-revocation halt marker (T-303 Slice 2, D2).
///
/// One row per owner whose sync drain proved session-revoked (second 401
/// after refresh, or null session mid-drain). While a row exists, that
/// owner's drain stays halted with queue rows pending and counters frozen;
/// absence means zero behavior change. Survives kill/restart; wiped on
/// sign-out with all other rider data (a clean sign-out implies no dirty
/// rows, hence no live halt — a stale marker must never block a future
/// drain for the same UID).
class AuthHaltMarkers extends Table {
  /// The halted owner's Firebase UID. Primary key: one halt per owner.
  TextColumn get ownerUid => text()();

  /// Device-clock time the halt armed (bookkeeping only, never a cursor).
  DateTimeColumn get haltedAt => dateTime()();

  /// Which proof armed it (`AuthRevokeSource` name): `second401` or
  /// `nullSession`. Fixed strings, never parsed back into behavior beyond
  /// distinguishing the two arming paths.
  TextColumn get armingSource => text()();

  @override
  Set<Column<Object>> get primaryKey => {ownerUid};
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
    AuthHaltMarkers,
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
  /// v10 adds `auth_halt_markers` (T-303 Slice 2, D2).
  @override
  int get schemaVersion => 10;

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
      // v10 adds the T-303 auth-halt marker table. It never existed
      // before, so every device below v10 creates it.
      if (from < 10) {
        await m.createTable(authHaltMarkers);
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
  /// When a future ticket adds a new rider-owned table it must also add a
  /// delete call here -- this method is the canonical list of rider data.
  /// (T-303 Slice 2 adds the halt marker: a clean sign-out implies no
  /// dirty rows and hence no live halt, so a stale marker must never
  /// survive to block a future drain for the same UID.)
  Future<void> clearRiderData() => transaction(() async {
    await delete(unresolvedBikeCaptures).go();
    await delete(fillUps).go();
    await delete(syncQueueEntries).go();
    await delete(riderMetrics).go();
    await delete(syncWatermarks).go();
    await delete(syncConflicts).go();
    await delete(authHaltMarkers).go();
  });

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
      queuedWrites: queued.length,
      unresolvedConflicts: conflicts.length,
    );
  }
}
