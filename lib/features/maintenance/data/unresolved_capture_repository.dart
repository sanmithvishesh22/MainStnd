// T-104 Sections 11 and 12 -- the local capture, and the only two mutations
// it ever undergoes.
//
// Deliberately dumb. Nothing here decides anything: the resolver decides, the
// caller records. In particular there is no hook into reference-data
// hydration, which is how Section 12's "captures are NOT automatically
// retried" holds -- not because a flag is checked, but because no such code
// path exists to disable.
//
// Local only. firestore.rules requires a non-empty vehicleId on every bike
// create and freezes it on update, so a capture has no legal cloud shape and
// never leaves the device.

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Reads and writes the local `unresolved_bike_captures` table.
class UnresolvedCaptureRepository {
  UnresolvedCaptureRepository(this._db);

  final AppDatabase _db;

  /// Records one unresolved selection, exactly as the rider made it.
  ///
  /// [brand] and [model] are stored even when the catalog has no such brand or
  /// model -- Section 11 preserves the user-supplied value rather than nulling
  /// it. [variant] is the effective, canonical variant; [requestedVariant] is
  /// set only when Section 2's fallback fired. [displacement] is the canonical
  /// catalog value, or null for "I don't know".
  ///
  /// Returns the new row id.
  Future<int> create({
    required String brand,
    required String model,
    required String variant,
    String? requestedVariant,
    required int selectedYear,
    double? displacement,
  }) {
    return _db
        .into(_db.unresolvedBikeCaptures)
        .insert(
          UnresolvedBikeCapturesCompanion.insert(
            brand: brand,
            model: model,
            variant: variant,
            requestedVariant: Value(requestedVariant),
            selectedYear: selectedYear,
            displacement: Value(displacement),
            // No vehicleId, and none invented. The table's CHECK constraint
            // refuses the alternative.
            status: captureStatusUnresolved,
          ),
        );
  }

  Future<List<UnresolvedBikeCaptureRow>> all() =>
      _db.select(_db.unresolvedBikeCaptures).get();

  /// True when at least one capture is still unresolved.
  ///
  /// Written for T-110's Phase 1 guard: sign-out refused while such a row
  /// existed, because the push queue was a Phase 2 item so nothing could have
  /// backed it up. Phase 2 replaced that predicate with
  /// `AppDatabase.dirtyRiderData`, which counts the same rows alongside the
  /// other rider-owned tables, so sign-out no longer calls this. It remains the
  /// feature-local way to ask the question. Read-only, like everything else
  /// this predicate touches -- asking the question must never change the answer.
  ///
  /// A *resolved* capture does not count. It is not a separate rule, it is the
  /// same one: `markResolved` writes the real vehicleId, so that row now has a
  /// legal cloud shape and is ordinary rider data, which the Phase 2 dirty-row
  /// check owns along with everything else.
  Future<bool> hasUnresolved() async {
    final UnresolvedBikeCaptureRow? row =
        await (_db.select(_db.unresolvedBikeCaptures)
              ..where(
                (UnresolvedBikeCaptures t) =>
                    t.status.equals(captureStatusUnresolved),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<UnresolvedBikeCaptureRow?> find(int captureId) =>
      (_db.select(_db.unresolvedBikeCaptures)
            ..where((UnresolvedBikeCaptures t) => t.id.equals(captureId)))
          .getSingleOrNull();

  /// Section 12: an explicit retry that resolves keeps the same capture.
  ///
  /// Status becomes resolved, the real [vehicleId] and [resolvedAt] are
  /// written, and every original input field is left exactly as it was -- the
  /// companion names only the three columns that change. No replacement row is
  /// created, here or anywhere.
  ///
  /// Throws [StateError] if the capture is already resolved. That is what
  /// "once resolved it stays resolved, and a catalog refresh does not
  /// re-resolve it" looks like when written as code rather than as a comment.
  Future<void> markResolved({
    required int captureId,
    required String vehicleId,
    required DateTime resolvedAt,
  }) async {
    if (vehicleId.trim().isEmpty) {
      throw ArgumentError.value(
        vehicleId,
        'vehicleId',
        'A resolved capture needs the real catalog id, never a placeholder',
      );
    }
    await _db.transaction(() async {
      final UnresolvedBikeCaptureRow? row = await find(captureId);
      if (row == null) {
        throw StateError('No unresolved capture with id $captureId');
      }
      if (row.status == captureStatusResolved) {
        throw StateError(
          'Capture $captureId already resolved to ${row.vehicleId}; '
          'Section 12 keeps it that way',
        );
      }
      await (_db.update(_db.unresolvedBikeCaptures)..where(
            (UnresolvedBikeCaptures t) => t.id.equals(captureId),
          ))
          .write(
            UnresolvedBikeCapturesCompanion(
              status: const Value(captureStatusResolved),
              vehicleId: Value(vehicleId),
              resolvedAt: Value(resolvedAt),
            ),
          );
    });
  }
}
