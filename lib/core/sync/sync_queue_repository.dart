// T-203 D3 — read model for terminally-failed sync entries.
//
// Exposes a reactive count of queue rows in the terminal 'failed' state for a
// given rider, across all entity types. Owner-scoped, no UI: T-203 owns the
// state, not the display (the boundary keeps widgets/badges out of scope).
//
// The count is derived from the first-class 'failed' status (D6) and never by
// string-matching errorReason — that is exactly the distinction the ticket
// requires ("count queryable" without parsing the reason text).

import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Terminal failure status. Mirrors the processor's terminal state (D6); kept
/// as a private const here so this read model does not depend on the processor.
const String _statusFailed = 'failed';

class SyncQueueRepository {
  SyncQueueRepository(this._db);

  final AppDatabase _db;

  /// Emits the number of terminally-'failed' queue entries for [ownerUid],
  /// across every entity type, and re-emits whenever that count changes.
  ///
  /// 'pending' (retrying) rows are excluded — only the terminal state counts.
  /// Owner-scoped so one rider never sees another's failures.
  Stream<int> failedCount(String ownerUid) {
    final count = _db.syncQueueEntries.id.count();
    final query = _db.selectOnly(_db.syncQueueEntries)
      ..addColumns([count])
      ..where(
        Expression.and([
          _db.syncQueueEntries.ownerUid.equals(ownerUid),
          _db.syncQueueEntries.syncStatus.equals(_statusFailed),
        ]),
      );
    return query.map((row) => row.read(count) ?? 0).watchSingle();
  }
}
