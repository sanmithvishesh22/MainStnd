// T-110, Phase 1 half -- the refusal, and nothing else.
//
// Imports nothing. Both collaborators arrive as functions, which is what lets
// this live in `auth` while asking `maintenance` a question: the pre-commit
// hook forbids features/<a> -> features/<b>, and a callback is not an import.
// `main.dart` -- the composition root, and the file the hook exempts -- is
// where the two sides are actually joined, exactly as T-111 joined them for
// the uid.
//
// Phase 1 only. Here "unsynced" collapses to "does T-104's capture row exist",
// because the push queue is a Phase 2 item and nothing can drain that row
// before then. One predicate, not a queue. Phase 2 replaces the predicate with
// real dirty-row tracking; the shape below does not change when it does.

/// What one sign-out attempt did.
enum SignOutOutcome {
  /// The guard found nothing unsynced and the sign-out ran.
  signedOut,

  /// An unresolved capture is on the device. Nothing was signed out and
  /// nothing was cleared.
  refusedUnresolvedCapture,
}

/// Checks before signing out, and refuses rather than proceeding.
///
/// The guard never deletes, mutates, retries or resolves a capture -- it only
/// asks whether one exists. On a refusal it does not call [signOut], so the
/// session is left exactly as it was.
class SignOutGuard {
  const SignOutGuard({
    required this.hasUnresolvedCapture,
    required this.signOut,
  });

  /// True when at least one capture on the device is still unresolved.
  final Future<bool> Function() hasUnresolvedCapture;

  /// The existing `AuthRepository.signOut`, passed in unchanged.
  final Future<void> Function() signOut;

  /// The one message the rider sees. Held here rather than in the widget so
  /// the refusal and its wording cannot drift apart.
  static const String refusalMessage =
      'Sign-out is unavailable: a bike on this device could not be matched to '
      'the catalogue yet, and that record has not been backed up. Signing out '
      'now would lose it.';

  Future<SignOutOutcome> call() async {
    if (await hasUnresolvedCapture()) {
      return SignOutOutcome.refusedUnresolvedCapture;
    }
    await signOut();
    return SignOutOutcome.signedOut;
  }
}
