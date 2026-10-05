// Defense-in-depth Firestore operation limiter.
//
// Guards automatic, repeatable one-shot Firestore operations (reminder
// reconciliation, inbound pulls) against accidental runaway repetition.
// It is NOT a fix for any known bug and NOT a Firebase usage quota: the
// listener audit found no leak, so these limits only ever engage on
// abnormal repetition. Normal operation never reaches them.
//
// Deliberately narrow:
// - Realtime snapshots/listeners are NEVER gated (rendering paths).
// - Auth, user-initiated writes, and queued-write processing are NEVER
//   gated (correctness-critical).
// - Only the composition root applies it, to automatic triggers.
// - Denial is a silent skip: no state is mutated, nothing is deleted, and
//   the next trigger re-evaluates. Skipped pulls/reconciles are
//   self-healing (watermarks persist; the scheduler re-reads live state).
//
// Deterministic and dependency-free (no Flutter, no Firebase, no I/O):
// time comes from an injectable clock so tests control it exactly. The
// limiter keeps no user data beyond in-memory scope keys (uids), cleared
// by [resetScope]/[resetAll], and performs zero Firestore reads itself.

/// Operation keys guarded by [FirestoreRateLimiter].
abstract final class FirestoreRateOps {
  /// Automatic reminder-schedule re-evaluation (init, resume, local-write
  /// trigger, hydration landing). Explicit user saves bypass the limiter.
  static const String reconcile = 'reconcile';

  /// Automatic inbound pull legs (drain poll, debounced writes, resume).
  static const String pull = 'pull';
}

/// Per-operation protection limits.
///
/// Cooldowns do the real work (duplicate bursts coalesce); the rolling
/// window is a second layer against sustained abnormal repetition. Values
/// are conservative defaults chosen against existing cadences (drain poll
/// 30s, drain debounce 2s): steady-state triggers always pass, only
/// stacked duplicates are skipped.
class FirestoreRateLimit {
  const FirestoreRateLimit({
    required this.maxOperations,
    required this.window,
    required this.cooldown,
  });

  /// Maximum allowed acquisitions within [window].
  final int maxOperations;

  /// Rolling window for [maxOperations].
  final Duration window;

  /// Minimum time between two allowed acquisitions of the same key.
  final Duration cooldown;
}

/// Well-known limits. Single location; easy to change later.
///
/// Chosen against existing cadences so steady-state triggers ALWAYS pass:
/// the drain poll fires every 30s (60 pulls per 30min < 120 max) and
/// reconcile is event-driven (near-zero steady state). Only stacked
/// duplicates hit the cooldowns, and only sustained abnormal repetition
/// could approach a window cap.
abstract final class FirestoreRateDefaults {
  /// Reconcile fires on init, resume, every local write, and hydration.
  /// 10s cooldown coalesces write bursts; 120/10min is far above any
  /// legitimate burst.
  static const FirestoreRateLimit reconcile = FirestoreRateLimit(
    maxOperations: 120,
    window: Duration(minutes: 10),
    cooldown: Duration(seconds: 10),
  );

  /// Pulls fire on the 30s poll plus debounced writes and resumes. 20s
  /// cooldown never blocks the steady poll, only stacked duplicates.
  static const FirestoreRateLimit pull = FirestoreRateLimit(
    maxOperations: 120,
    window: Duration(minutes: 30),
    cooldown: Duration(seconds: 20),
  );

  static FirestoreRateLimit forOperation(
    String operation, [
    Map<String, FirestoreRateLimit> overrides = const {},
  ]) {
    final custom = overrides[operation];
    if (custom != null) return custom;
    switch (operation) {
      case FirestoreRateOps.reconcile:
        return reconcile;
      case FirestoreRateOps.pull:
        return pull;
      default:
        // Unknown operations get the strictest known profile rather than
        // an unlimited pass: fail closed on configuration mistakes.
        return reconcile;
    }
  }
}

class FirestoreRateLimiter {
  /// [now] defaults to wall-clock time; tests inject a fake clock.
  /// [limits] overrides per-operation profiles (tests use tight values to
  /// prove window mechanics deterministically); defaults apply otherwise.
  FirestoreRateLimiter({
    DateTime Function()? now,
    Map<String, FirestoreRateLimit>? limits,
  })  : _now = now ?? DateTime.now,
        _limits = limits ?? const {};

  final DateTime Function() _now;
  final Map<String, FirestoreRateLimit> _limits;

  /// Acquisition timestamps per `<scope>/<operation>`, pruned on access.
  final Map<String, List<DateTime>> _hits = {};

  /// Attempt one guarded operation. Returns true when allowed (and records
  /// the acquisition) or false when the cooldown or rolling window denies
  /// it. Pure predicate otherwise: denial mutates nothing but pruning.
  bool tryAcquire({required String scope, required String operation}) {
    final limit = FirestoreRateDefaults.forOperation(operation, _limits);
    final key = '$scope/$operation';
    final now = _now();
    final cutoff = now.subtract(limit.window);
    final hits = _hits.putIfAbsent(key, () => <DateTime>[]);
    hits.removeWhere((t) => t.isBefore(cutoff) || t.isAfter(now));
    if (hits.isNotEmpty) {
      final sinceLast = now.difference(hits.last);
      if (sinceLast < limit.cooldown) return false;
    }
    if (hits.length >= limit.maxOperations) return false;
    hits.add(now);
    return true;
  }

  /// Forget one scope (call on sign-out/session change).
  void resetScope(String scope) {
    _hits.removeWhere((key, _) => key.startsWith('$scope/'));
  }

  /// Forget all scopes (tests, full reset).
  void resetAll() => _hits.clear();
}
