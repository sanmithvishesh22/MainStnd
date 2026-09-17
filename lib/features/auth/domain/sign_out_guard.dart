// T-110 -- the account transition: check, refuse, or wipe then sign out.
//
// Phase 2. The Phase 1 half asked one question ("does T-104's capture row
// exist") because the push queue did not exist yet. That predicate is now the
// real dirty-row check, and the sequence Phase 1 had to compose in `main.dart`
// lives here instead -- one place, so the ordering the ticket's midway-failure
// guarantee depends on cannot be written twice and drift.
//
// The collaborators still arrive as functions. That is what lets this live in
// `auth` while asking the database a question and calling Firebase: the
// pre-commit hook forbids features/<a> -> features/<b>, and `main.dart` -- the
// composition root, and the file the hook exempts -- is where the sides are
// joined, exactly as T-111 joined them for the uid.
//
// This class does not acquire the write barrier. The caller holds it across the
// whole call, because dirty-check -> wipe -> sign-out is one critical section
// with exactly one acquisition (D3b points 3 and 9).

import '../../../core/database/rider_dirty_state.dart';

/// What one sign-out attempt did.
enum SignOutOutcome {
  /// Nothing on the device was unbacked-up, so rider data was cleared and the
  /// sign-out ran.
  signedOut,

  /// Rider-owned data on the device has not been backed up. Nothing was
  /// cleared and nothing was signed out.
  refusedUnsyncedData,
}

/// Checks before signing out, and refuses rather than proceeding.
///
/// The refusal path calls neither [clearRiderData] nor [signOut], so the
/// session and the data are left exactly as they were. On the proceeding path
/// the wipe comes first and its failure propagates before [signOut] is
/// reached: never destroy local data in response to an error, and never end
/// the session while the data it belongs to is still half-present.
class SignOutGuard {
  const SignOutGuard({
    required this.dirtyRiderData,
    required this.clearRiderData,
    required this.signOut,
  });

  /// Counts of rider-owned rows not yet confirmed backed up, for the
  /// authenticated rider. `AppDatabase.dirtyRiderData` bound to the uid.
  final Future<RiderDirtyState> Function() dirtyRiderData;

  /// `AppDatabase.clearRiderData` -- the non-acquiring wipe worker.
  final Future<void> Function() clearRiderData;

  /// The existing `AuthRepository.signOut`, passed in unchanged.
  final Future<void> Function() signOut;

  /// The refusal shown when the only unbacked-up data is an unresolved
  /// capture. Kept verbatim from Phase 1 because the device acceptance
  /// recorded in `Tickets.md` was observed against this exact wording.
  static const String refusalMessage =
      'Sign-out is unavailable: a bike on this device could not be matched to '
      'the catalogue yet, and that record has not been backed up. Signing out '
      'now would lose it.';

  /// Names what has not been backed up (T-110 criterion 2: the refusal names
  /// the unsynced records). Held here rather than in the widget so the refusal
  /// and its wording cannot drift apart -- the teammate's confirmation screen
  /// renders this string, it does not compose one.
  static String refusalFor(RiderDirtyState state) {
    assert(state.isDirty, 'a clean device has nothing to refuse over');
    if (state.unresolvedCaptures > 0 &&
        state.pendingFillUps == 0 &&
        state.queuedWrites == 0 &&
        state.unresolvedConflicts == 0) {
      return refusalMessage;
    }
    const String captureOne = 'bike not yet matched to the catalogue';
    const String captureMany = 'bikes not yet matched to the catalogue';
    final parts = <String>[
      if (state.unresolvedCaptures > 0)
        _plural(state.unresolvedCaptures, captureOne, captureMany),
      if (state.pendingFillUps > 0)
        _plural(state.pendingFillUps, 'fill-up', 'fill-ups'),
      if (state.queuedWrites > 0)
        _plural(state.queuedWrites, 'pending upload', 'pending uploads'),
      if (state.unresolvedConflicts > 0)
        _plural(state.unresolvedConflicts, 'unsaved overwritten edit',
            'unsaved overwritten edits'),
    ];
    return 'Sign-out is unavailable: ${_join(parts)} on this device have not '
        'been backed up yet. Signing out now would lose them.';
  }

  static String _plural(int n, String one, String many) =>
      n == 1 ? '$n $one' : '$n $many';

  static String _join(List<String> parts) => parts.length == 1
      ? parts.single
      : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';

  /// Runs the transition. [refusal] is the rider-facing message on a refusal
  /// and null otherwise.
  Future<({SignOutOutcome outcome, String? refusal})> call() async {
    final RiderDirtyState state = await dirtyRiderData();
    if (state.isDirty) {
      return (
        outcome: SignOutOutcome.refusedUnsyncedData,
        refusal: refusalFor(state),
      );
    }
    await clearRiderData();
    await signOut();
    return (outcome: SignOutOutcome.signedOut, refusal: null);
  }
}
