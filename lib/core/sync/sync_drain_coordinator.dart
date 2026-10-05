// T-201 — foreground drain triggers for outbound sync (D4/D6).
//
// The processor never schedules itself (T-203). These are the exactly three
// foreground triggers that decide *when* to drain the outbound queue, with no
// new package and no background execution (T-201 D4):
//   1. a debounced drain after a local write that enqueues sync work,
//   2. an immediate drain on app-lifecycle resume,
//   3. a ~30 s foreground poll.
//
// Single-flight inside SyncQueueProcessor (T-201 D5) is the real guard against
// overlapping passes, so these triggers may fire freely — a redundant fire is
// coalesced there. Nothing here reads FirebaseAuth or touches Firebase: the uid
// is captured by the [drain] callback the composition root supplies (T-201 D6).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A process-wide "drain the outbound queue soon" signal (T-201 D4, trigger 1).
///
/// The local write path calls [requestDrain] after a write that enqueues sync
/// work; the signed-in [SyncDrainCoordinator] listens and debounces. This is
/// the small explicit seam that keeps `processPending` calls out of the
/// repositories — they depend on neither the drain machinery nor FirebaseAuth.
class SyncTrigger extends ChangeNotifier {
  void requestDrain() => notifyListeners();
}

/// The explicit seam (T-201 D4, trigger 1) write paths call after a
/// write enqueues sync work: `ref.read(syncTriggerProvider).requestDrain()`.
/// The signed-in coordinator in main.dart listens to this and debounces, so
/// repositories never import the drain machinery or call processPending
/// directly. App-scoped: one instance for the container's life. Lives in
/// core (not a feature) so every feature's repositories share the single
/// trigger the coordinator listens to.
final syncTriggerProvider = Provider<SyncTrigger>((ref) {
  final trigger = SyncTrigger();
  ref.onDispose(trigger.dispose);
  return trigger;
});

/// Owns the three foreground drain triggers (T-201 D4) for one signed-in
/// session. It never reads auth — the uid lives inside the [drain] callback
/// (T-201 D6) — and never touches Firebase.
///
/// Cancellation is centralised (T-201 D6): [stop] and [dispose] cancel every
/// timer and unsubscribe the local-write listener, so no drain runs during
/// sign-out or after the session ends.
class SyncDrainCoordinator {
  SyncDrainCoordinator({
    required this._drain,
    this._localWriteTrigger,
    // 500ms coalesces rapid same-action bursts (multi-row writes from one
    // save) while starting the drain essentially immediately after an
    // isolated write. The 30s poll remains the backstop.
    this._debounce = const Duration(milliseconds: 500),
    this._pollInterval = const Duration(seconds: 30),
    this.onPull,
  });

  final Future<void> Function() _drain;
  final Listenable? _localWriteTrigger;
  final Duration _debounce;
  final Duration _pollInterval;

  /// Optional inbound leg (T-301 Slice 3). Invoked on the same three
  /// triggers as the outbound drain, with the same fire-and-forget +
  /// callee-side single-flight contract. Null until the composition root
  /// wires pull; the outbound path is unaffected either way.
  final Future<void> Function()? onPull;

  Timer? _poll;
  Timer? _debounceTimer;
  bool _running = false;
  bool _disposed = false;

  /// Starts the foreground poll and subscribes to the local-write trigger.
  /// Idempotent; a no-op after [dispose].
  void start() {
    if (_disposed || _running) return;
    _running = true;
    _localWriteTrigger?.addListener(_onLocalWrite);
    _poll = Timer.periodic(_pollInterval, (_) => _fire());
  }

  /// Cancels the poll and debounce timers and unsubscribes. Idempotent. The
  /// instance can be [start]ed again — used when a sign-out is refused and the
  /// session stays signed in (T-201 D6).
  void stop() {
    _running = false;
    _localWriteTrigger?.removeListener(_onLocalWrite);
    _poll?.cancel();
    _poll = null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  /// Trigger 2: an app-lifecycle resume drains immediately (T-201 D4).
  void onResume() {
    if (_running) _fire();
  }

  /// Permanently tears the coordinator down (call from the host's dispose,
  /// T-201 D6). After this, [start] is a no-op.
  void dispose() {
    _disposed = true;
    stop();
  }

  /// Trigger 1: coalesce a burst of local writes into one drain after the
  /// debounce window.
  void _onLocalWrite() {
    if (!_running) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounce, _fire);
  }

  void _fire() {
    if (!_running) return;
    // Fire-and-forget: the processor records per-entry outcomes itself and is
    // single-flighted, so a redundant fire is coalesced. The catch is
    // belt-and-braces so a background tick can never surface an unhandled
    // async error (e.g. a transient DB read error inside a pass).
    unawaited(_drain().catchError((Object _) {}));
    // Same contract for the inbound leg: the pull coordinator is
    // single-flighted per uid and contains its own failures (watermark
    // only advances inside committed transactions).
    final pull = onPull;
    if (pull != null) unawaited(pull().catchError((Object _) {}));
  }
}
