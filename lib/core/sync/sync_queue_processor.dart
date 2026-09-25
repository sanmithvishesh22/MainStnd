// T-201 Slice 3 — outbound sync queue processor.
// T-203 — terminal vs retryable failure semantics.
//
// Reads pending SyncQueueEntries for a given ownerUid, reconstructs each
// entity from its Drift table, and pushes it to Firestore via [SyncWriter].
//
// [SyncWriter] is a typedef so tests can inject a stub without touching
// Firestore. Production callers pass [firestoreSyncWriter]
// (core/sync/firestore_sync_writer.dart), which is the only sync file that
// knows about Firebase. This processor is deliberately Firebase-free: it only
// ever catches a typed [SyncFailure] (T-203 D1).
//
// State machine (T-203 D6): 'pending' means retrying, 'failed' means terminal.
// This processor selects 'pending' only. A retryable failure leaves the row
// pending, bumps retryCount and records lastAttemptedAt (so the existing
// exponential backoff applies). A permanent failure moves the row to 'failed'
// with a typed failureCode and is never selected again.
//
// Backoff: pending entries that have previously failed are skipped until
// lastAttemptedAt + backoffDuration(retryCount) has elapsed. The caller
// determines how often to call [processPending] — this class never schedules.

import 'package:drift/drift.dart' show Expression, Value;

import '../database/app_database.dart';
import 'backend_sync_writer.dart';
import 'sync_failure.dart';

/// Writes one document to Firestore at [path] with [data].
///
/// Must use set() (not create/update) semantics so retries are idempotent.
typedef SyncWriter = Future<void> Function(
  String path,
  Map<String, dynamic> data,
);

/// Backoff durations indexed by retry count (0 = first failure, 1 = second, …).
/// Capped at 30 minutes.
Duration _backoffDuration(int retryCount) {
  if (retryCount <= 0) return Duration.zero;
  const max = Duration(minutes: 30);
  final seconds = 30 * (1 << (retryCount - 1)); // 30s, 60s, 120s, 240s, ...
  return Duration(seconds: seconds) < max ? Duration(seconds: seconds) : max;
}

/// Maps entityType to its Firestore sub-collection name.
String _collectionName(String entityType) {
  switch (entityType) {
    case 'fill_up':
      return 'fillUps';
    case 'rider_metrics':
      return 'riderMetrics';
    default:
      throw ArgumentError('Unknown entityType: $entityType');
  }
}

/// Queue status values. 'pending' rows are eligible for a push attempt;
/// 'failed' rows are terminal and never selected (T-203 D6).
const String _statusPending = 'pending';
const String _statusFailed = 'failed';

/// Proof that the D2 clear condition held, supplied by Slice 3 recovery:
/// the owning UID re-authenticated and a drain pass completed with no
/// auth-terminal failure. Carried as a value (not a bare UID) so a call
/// site cannot clear by naming an owner alone.
class AuthRecoveryProof {
  const AuthRecoveryProof({required this.ownerUid});

  /// The UID that re-authenticated and proved a clean drain pass.
  final String ownerUid;
}

class SyncQueueProcessor {
  SyncQueueProcessor(this._db, this._write, {this._backendWriter});

  final AppDatabase _db;
  final SyncWriter _write;

  /// Optional backend transport (T-301 Slice 2, D301-B7). When present,
  /// backend-routed entries go through it; every other entry keeps the
  /// legacy [_write] path. Only fill_up and rider_metrics are routed:
  /// they are the only entityTypes the queue ever contains (both producers
  /// live in FillUpRepository.create; Bike/profile/ServiceRecords write
  /// Firestore directly and never enqueue), so no broader routing table
  /// exists to maintain.
  final BackendSyncWriter? _backendWriter;

  /// Entity types routed through the backend when [_backendWriter] is set.
  /// Anything else keeps the direct Firestore path (future direct-write
  /// entities land here by default — allowlist, not blocklist).
  static bool isBackendRouted(String entityType) =>
      entityType == 'fill_up' || entityType == 'rider_metrics';

  /// One in-flight drain per [ownerUid] (T-201 D5). A second call for a uid
  /// already draining joins the running Future instead of starting a second
  /// pass; the entry is cleared on completion (success or throw) so the next
  /// call runs a fresh pass. Keyed by uid, so two different owners drain
  /// independently. This is the only single-flight guard — no `runRiderWrite`
  /// is held around the network I/O (T-201 D5).
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};

  /// Owner UIDs whose drain is halted on session revocation (T-303 D1/D8).
  /// Backed by the durable `auth_halt_markers` table (T-303 Slice 2, D2):
  /// this set is its loaded in-process view. While an owner is present,
  /// no queued entry for that owner is sent, selected, or retried; rows
  /// stay `pending` with frozen counters so re-authentication resumes
  /// them. Keyed by owner, so one rider's halt never affects another's
  /// drain, and rows never change owner.
  final Set<String> _authHaltedOwners = <String>{};

  /// Whether the durable halt markers have been loaded into [_authHaltedOwners]
  /// yet in this process (T-303 Slice 2, D2). Loaded lazily on first drain
  /// interaction so construction stays synchronous; arm/clear write through
  /// to both, keeping the cache coherent without invalidation.
  bool _haltsLoaded = false;

  /// Whether [ownerUid]'s drain is currently halted on session revocation.
  /// Observation seam for tests and (later) the recovery UI. Reflects the
  /// loaded durable state; ground truth lives in `auth_halt_markers`.
  bool isAuthHalted(String ownerUid) => _authHaltedOwners.contains(ownerUid);

  /// Loads durable halt markers into the in-process gate (T-303 Slice 2,
  /// D2). Runs once per instance, on first drain interaction, so a fresh
  /// process reconstructs halts without issuing any backend call. Arm and
  /// clear write through to both representations, so no invalidation is
  /// needed afterwards.
  Future<void> _ensureHaltsLoaded() async {
    if (_haltsLoaded) return;
    final rows = await _db.select(_db.authHaltMarkers).get();
    _authHaltedOwners.addAll(rows.map((r) => r.ownerUid));
    _haltsLoaded = true;
  }

  /// Arms (or re-arms) the durable halt for [ownerUid] (T-303 Slice 2, D2).
  ///
  /// Single-statement upsert: one row per owner by primary key, so
  /// concurrent arms converge on one logical marker with the latest
  /// arming source. Consistency-first ordering — the durable write lands
  /// before the in-memory flag: if the write itself fails, no halt is
  /// recorded anywhere and the safe direction (retry, never a halt the
  /// next launch cannot see) holds. Crash between the two is unobservable
  /// (the process is gone either way) and restart reloads from the table.
  Future<void> _armAuthHalt(String ownerUid, AuthRevokeSource source) async {
    try {
      await _db
          .into(_db.authHaltMarkers)
          .insertOnConflictUpdate(
            AuthHaltMarkersCompanion.insert(
              ownerUid: ownerUid,
              haltedAt: DateTime.now(),
              armingSource: source.name,
            ),
          );
    } catch (_) {
      return;
    }
    _authHaltedOwners.add(ownerUid);
  }

  /// Clears [ownerUid]'s halt marker once the D2 condition provably held,
  /// attested by [proof] (Slice 3 recovery supplies it). Returns true iff
  /// a marker existed and the proof names the same owner; false leaves
  /// everything untouched. A proof for another owner can never clear this
  /// owner's marker, and mere authentication (without proof) clears
  /// nothing — there is no other clearing path.
  Future<bool> clearAuthHalt({
    required String ownerUid,
    required AuthRecoveryProof proof,
  }) async {
    if (proof.ownerUid != ownerUid) return false;
    final deleted =
        await (_db.delete(
          _db.authHaltMarkers,
        )..where((t) => t.ownerUid.equals(ownerUid))).go();
    if (deleted == 0) return false;
    _authHaltedOwners.remove(ownerUid);
    return true;
  }

  /// Processes all pending queue entries for [ownerUid], single-flighted per
  /// uid (T-201 D5). Skips entries still within their backoff window. 'failed'
  /// rows are terminal and are never selected (T-203 D6).
  ///
  /// Returns immediately — without touching the database — when the owner
  /// is auth-halted (T-303 D8): halted rows are retained, not retried.
  ///
  /// Returns normally regardless of individual push failures; a pass that
  /// throws still clears the in-flight entry via [Future.whenComplete].
  Future<void> processPending(String ownerUid) {
    // Fast path: already-known halt short-circuits without touching the
    // database (T-303 D8). First-ever interaction loads durable state
    // inside [_run] before any backend call, so overlapping callers still
    // join the identical in-flight Future (T-201 D5).
    if (_authHaltedOwners.contains(ownerUid)) return Future<void>.value();
    // Block body (not `=> _inFlight.remove(...)`): whenComplete awaits any
    // Future its action returns, and Map.remove returns the very Future being
    // completed here — an arrow would make it await itself and hang. The block
    // discards that return, so the entry clears and the pass completes.
    return _inFlight[ownerUid] ??= _run(ownerUid).whenComplete(() {
      _inFlight.remove(ownerUid);
    });
  }

  Future<void> _run(String ownerUid) async {
    // Durable halt reconstructs here on first pass, before any backend
    // call, so a fresh process observes halts (T-303 Slice 2, D2).
    await _ensureHaltsLoaded();
    if (_authHaltedOwners.contains(ownerUid)) return;
    final entries = await (_db.select(_db.syncQueueEntries)
          ..where(
            (t) => Expression.and([
              t.ownerUid.equals(ownerUid),
              t.syncStatus.equals(_statusPending),
            ]),
          ))
        .get();

    final now = DateTime.now();

    for (final entry in entries) {
      // Halt gate (T-303 D1/D8): once this owner's session proves revoked,
      // the rest of the pass stops here — later entries receive zero
      // backend calls and frozen counters. Checked per entry (not just per
      // pass) so the entry that armed the halt is immediately followed by
      // silence within the same pass.
      if (_authHaltedOwners.contains(entry.ownerUid)) return;

      // Backoff check: skip if the last attempt is too recent.
      final last = entry.lastAttemptedAt;
      if (last != null) {
        final eligible = last.add(_backoffDuration(entry.retryCount));
        if (now.isBefore(eligible)) continue;
      }

      await _processEntry(entry, now);
    }
  }

  Future<void> _processEntry(
    SyncQueueEntryRow entry,
    DateTime attemptedAt,
  ) async {
    Map<String, dynamic>? data;
    try {
      data = await _buildPayload(entry);
    } catch (_) {
      // Entity reconstruction failed (e.g. the row was deleted). Skip.
      return;
    }
    if (data == null) return;

    final path =
        '${entry.parentPath}/${_collectionName(entry.entityType)}/${entry.entityId}';

    try {
      final backend = _backendWriter;
      if (backend != null && isBackendRouted(entry.entityType)) {
        final outcome = await backend.writeEntry(
          entry: entry,
          path: path,
          payload: data,
        );
        await _onBackendSuccess(entry, outcome);
      } else {
        await _write(path, data);
        await _onSuccess(entry);
      }
    } on SessionRevokedFailure catch (e) {
      // SESSION_AUTH_REVOKED (T-303 D1/D8): the owner's session is proven
      // invalid — halt the entire owner drain, not just this entry. The
      // row is deliberately untouched (stays pending, counters frozen, no
      // error recorded) so re-authentication resumes it; all local rider
      // data is preserved. Arming persists the marker (T-303 Slice 2, D2)
      // and flags the gate together; concurrent passes converge on the
      // single primary-keyed row and every later check observes it.
      await _armAuthHalt(entry.ownerUid, e.source);
      return;
    } on SyncFailure catch (failure) {
      // The edge classified this: permanent → terminal, retryable → stays
      // pending (T-203 D1/D6).
      await _onFailure(entry, attemptedAt, failure);
    } on Exception catch (e) {
      // An unclassified error (e.g. a test stub, or an unexpected client-side
      // error). Retryable by default — never treated as permanent (D1/D4).
      await _onFailure(entry, attemptedAt, SyncFailure.fromUnclassified(e));
    }
  }

  /// Reconstructs the Firestore payload for a queue entry.
  Future<Map<String, dynamic>?> _buildPayload(SyncQueueEntryRow entry) async {
    switch (entry.entityType) {
      case 'fill_up':
        final row = await (_db.select(_db.fillUps)
              ..where((t) => t.id.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'timestamp': row.timestamp,
          'litres': row.litres,
          'odometerKm': row.odometerKm,
          'isFullTank': row.isFullTank,
          'odometerWasReset': row.odometerWasReset,
          if (row.costInr != null) 'costInr': row.costInr,
          if (row.ocrConfidence != null) 'ocrConfidence': row.ocrConfidence,
          'wasManuallyCorrected': row.wasManuallyCorrected,
          if (row.correctedFields.isNotEmpty)
            'correctedFields': row.correctedFields,
          if (row.odometerPhotoUrl != null)
            'odometerPhotoUrl': row.odometerPhotoUrl,
          if (row.pumpMeterPhotoUrl != null)
            'pumpMeterPhotoUrl': row.pumpMeterPhotoUrl,
          if (row.odometerOcrRawText != null)
            'odometerOcrRawText': row.odometerOcrRawText,
          if (row.pumpMeterOcrRawText != null)
            'pumpMeterOcrRawText': row.pumpMeterOcrRawText,
        };

      case 'rider_metrics':
        final row = await (_db.select(_db.riderMetrics)
              ..where((t) => t.ownerUid.equals(entry.entityId)))
            .getSingleOrNull();
        if (row == null) return null;
        return {
          'fillUpsLogged': row.fillUpsLogged,
          'updatedAt': row.updatedAt,
        };

      default:
        return null;
    }
  }

  Future<void> _onSuccess(SyncQueueEntryRow entry) async {
    // Mark fill_up row as no longer pending.
    if (entry.entityType == 'fill_up') {
      await (_db.update(_db.fillUps)
            ..where((t) => t.id.equals(entry.entityId)))
          .write(const FillUpsCompanion(pendingSync: Value(false)));
    }
    // Remove the queue entry.
    await (_db.delete(_db.syncQueueEntries)
          ..where((t) => t.id.equals(entry.id)))
        .go();
  }

  /// Backend success (T-301 Slice 2, D301-1/D301-5).
  ///
  /// ONE transaction commits the authoritative timestamp, the pendingSync
  /// clear, and the queue ack together, so success can never leave the
  /// queue removed without the timestamp or vice versa. (The legacy path
  /// above keeps its historical two-statement shape; convergence there
  /// rests on idempotent set(), unchanged.)
  ///
  /// Only fill_up rows store the authoritative timestamp. rider_metrics is
  /// derived from local FillUps and never an LWW source (D301-5): its
  /// queue row is acknowledged and the returned timestamp is not stored.
  /// Event timestamp and device-clock updatedAt are untouched.
  Future<void> _onBackendSuccess(
    SyncQueueEntryRow entry,
    BackendWriteOutcome outcome,
  ) async {
    await _db.transaction(() async {
      if (entry.entityType == 'fill_up') {
        await (_db.update(_db.fillUps)
              ..where((t) => t.id.equals(entry.entityId)))
            .write(FillUpsCompanion(
              pendingSync: const Value(false),
              authoritativeUpdatedAt: Value(outcome.authoritativeUpdatedAt),
            ));
      }
      await (_db.delete(_db.syncQueueEntries)
            ..where((t) => t.id.equals(entry.id)))
          .go();
    });
  }

  /// Records the outcome of a failed push (T-203 D6).
  ///
  /// Permanent failure → the row moves to the terminal 'failed' state carrying
  /// the typed [SyncFailure.code]; it is never selected again. Retryable
  /// failure → the row stays 'pending', retryCount is bumped and
  /// lastAttemptedAt is recorded so the existing exponential backoff applies.
  /// Either way the local entity row is left untouched (never destroyed in
  /// response to an error) and the raw error is preserved in errorReason for
  /// the log — the rider-facing message is derived from [failureCode], never
  /// from this string.
  Future<void> _onFailure(
    SyncQueueEntryRow entry,
    DateTime attemptedAt,
    SyncFailure failure,
  ) async {
    final update = _db.update(_db.syncQueueEntries)
      ..where((t) => t.id.equals(entry.id));

    if (failure.isPermanent) {
      await update.write(
        SyncQueueEntriesCompanion(
          syncStatus: const Value(_statusFailed),
          failureCode: Value(failure.code),
          retryCount: Value(entry.retryCount + 1),
          errorReason: Value(failure.logRepresentation),
          lastAttemptedAt: Value(attemptedAt),
        ),
      );
    } else {
      // Stays pending. syncStatus is intentionally not written — the row keeps
      // its 'pending' state. failureCode stays null: it is reserved for the
      // terminal classification only.
      await update.write(
        SyncQueueEntriesCompanion(
          retryCount: Value(entry.retryCount + 1),
          errorReason: Value(failure.logRepresentation),
          lastAttemptedAt: Value(attemptedAt),
        ),
      );
    }
  }
}
