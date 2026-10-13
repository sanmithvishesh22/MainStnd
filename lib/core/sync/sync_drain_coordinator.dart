// T-201 — foreground drain triggers for outbound sync (D4/D6).
//
// The processor never schedules itself (T-203). These are the foreground
// triggers that decide *when* to drain the outbound queue, with no new
// package and no background execution (T-201 D4):
//   1. a debounced drain after a local write that enqueues sync work,
//   2. an immediate (backoff-bypassing) drain on app-lifecycle resume,
//   3. a ~30 s foreground poll (the backstop; unchanged),
//   4. an immediate (backoff-bypassing) drain when connectivity is
//      restored, via [notifyConnectivityRestored], plus one initial drain
//      on [start] when [drainOnStart] is set (fresh launches with a backlog
//      no longer wait a full poll interval).
//
// Permanent-sync fix: restores used to be invisible until a poll/resume
// happened to land outside the retry backoff, and an enqueue that landed
// while a drain was running joined the single-flight no-op and was lost
// until the next poll. The coordinator now tracks its own in-flight drain
// and re-fires once when a wake arrives mid-flight (normal and urgent
// wakes tracked separately), so no trigger is ever lost and overlapping
// passes still cannot run (sequential re-fire + processor single-flight).
//
// Single-flight inside SyncQueueProcessor (T-201 D5) remains the guard
// against overlapping passes, so these triggers may fire freely — a
// redundant fire is coalesced there. Nothing here reads FirebaseAuth or
// touches Firebase: the uid is captured by the [drain]/[urgentDrain]
// callbacks the composition root supplies (T-201 D6).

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

/// Owns the foreground drain triggers (T-201 D4) for one signed-in
/// session. It never reads auth — the uid lives inside the [drain]/[urgentDrain]
/// callbacks (T-201 D6) — and never touches Firebase.
///
/// Cancellation is centralised (T-201 D6): [stop] and [dispose] cancel every
/// timer and unsubscribe the local-write listener, so no drain runs during
/// sign-out or after the session ends.
class SyncDrainCoordinator {
  SyncDrainCoordinator({
    required this._drain,
    this._urgentDrain,
    this._localWriteTrigger,
    // 500ms coalesces rapid same-action bursts (multi-row writes from one
    // save) while starting the drain essentially immediately after an
    // isolated write. The 30s poll remains the backstop.
    this._debounce = const Duration(milliseconds: 500),
    this._pollInterval = const Duration(seconds: 30),
    this.onPull,
    // False by default so the historical start() contract (arm only, used
    // by existing tests) is unchanged; the composition root passes true so
    // a fresh launch drains any backlog immediately instead of waiting a
    // full poll interval.
    this._drainOnStart = false,
  });

  final Future<void> Function() _drain;

  /// Backoff-bypassing drain used by resume, connectivity-restoration, and
  /// initial triggers (the processor re-probes immediately instead of
  /// waiting out the retry window). Null means [_drain] (historical
  /// single-callback callers are unaffected).
  final Future<void> Function()? _urgentDrain;
  Future<void> Function() get _urgent => _urgentDrain ?? _drain;

  final Listenable? _localWriteTrigger;
  final Duration _debounce;
  final Duration _pollInterval;
  final bool _drainOnStart;

  /// Optional inbound leg (T-301 Slice 3). Invoked on the same triggers as
  /// the outbound drain, with the same fire-and-forget + callee-side
  /// single-flight contract. Null until the composition root wires pull;
  /// the outbound path is unaffected either way.
  final Future<void> Function()? onPull;

  Timer? _poll;
  Timer? _debounceTimer;
  bool _running = false;
  bool _disposed = false;

  /// Own in-flight tracking so a wake that arrives mid-drain is re-fired
  /// afterwards instead of lost (the processor single-flight would join it
  /// into a no-op). Sequential: the follow-up runs after the current drain
  /// completes, so passes still never overlap.
  bool _fireInFlight = false;
  bool _wakePending = false;
  bool _wakeUrgent = false;

  /// Starts the foreground poll and subscribes to the local-write trigger.
  /// Idempotent; a no-op after [dispose]. With [drainOnStart], fires one
  /// urgent drain immediately so a launch with backlog does not wait out
  /// the first poll interval.
  void start() {
    if (_disposed || _running) return;
    _running = true;
    _localWriteTrigger?.addListener(_onLocalWrite);
    _poll = Timer.periodic(_pollInterval, (_) => _fire());
    if (_drainOnStart) _fire(urgent: true);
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
    _wakePending = false;
    _wakeUrgent = false;
  }

  /// Trigger 2: an app-lifecycle resume drains immediately (T-201 D4),
  /// bypassing the retry backoff — returning to the app is an explicit
  /// reachability moment, not a poll tick.
  void onResume() {
    if (_running) _fire(urgent: true);
  }

  /// Trigger 4: connectivity restoration wakes the normal outbound queue
  /// immediately, bypassing both the debounce window and the retry backoff.
  /// Never requires app reopen, refresh, sign-in, or manual sync. Safe to
  /// call any time (including mid-drain — the wake is re-fired afterwards);
  /// a no-op while stopped. This is the hook a platform connectivity signal
  /// calls; resume and initial-start share the same urgent path.
  void notifyConnectivityRestored() {
    if (!_running) return;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _fire(urgent: true);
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
    _debounceTimer = Timer(_debounce, () => _fire());
  }

  void _fire({bool urgent = false}) {
    if (!_running) return;
    if (_fireInFlight) {
      // Mid-drain wake: remember it (and its urgency) for the follow-up
      // instead of joining the in-flight pass as a no-op.
      _wakePending = true;
      if (urgent) _wakeUrgent = true;
      return;
    }
    _fireInFlight = true;
    // Fire-and-forget: the processor records per-entry outcomes itself and is
    // single-flighted, so a redundant fire is coalesced. The catch is
    // belt-and-braces so a background tick can never surface an unhandled
    // async error (e.g. a transient DB read error inside a pass).
    unawaited(_settle(urgent));
  }

  Future<void> _settle(bool urgent) async {
    try {
      await _doFire(urgent);
      while (_wakePending && _running) {
        _wakePending = false;
        final followUrgent = _wakeUrgent;
        _wakeUrgent = false;
        await _doFire(followUrgent);
      }
    } finally {
      _fireInFlight = false;
      // A wake that landed after the loop check but before the flag
      // cleared must not be lost.
      if (_wakePending && _running) {
        _wakePending = false;
        final followUrgent = _wakeUrgent;
        _wakeUrgent = false;
        _fire(urgent: followUrgent);
      }
    }
  }

  Future<void> _doFire(bool urgent) async {
    // Drain and pull run concurrently (historical shape); both contain
    // their own failures and both are awaited here only to sequence a
    // pending follow-up afterwards.
    final drainFuture = () async {
      try {
        await (urgent ? _urgent : _drain)();
      } catch (_) {}
    }();
    final pull = onPull;
    final pullFuture = pull == null
        ? null
        : () async {
            try {
              await pull();
            } catch (_) {}
          }();
    await drainFuture;
    if (pullFuture != null) await pullFuture;
  }
}
