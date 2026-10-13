// T-201 — foreground drain trigger coordination tests (D4/D6).
//
// The coordinator is pure timers + an injected callback, so fake time via
// tester.pump drives all three triggers deterministically with no real delay
// and no fake_async import (which is only a transitive dependency). Every test
// that start()s the coordinator cancels its timers in-body before returning:
// the binding's "Timer still pending" check runs when the body's fake-async
// zone unwinds, before any addTearDown fires, so a teardown-only cleanup would
// be too late for the periodic poll.

import 'dart:async';

import 'package:flutter/widgets.dart'; // SizedBox — flutter_test does not re-export it
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/sync/sync_drain_coordinator.dart';

void main() {
  testWidgets('13. a burst of local-write triggers debounces to one drain (D4)',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose); // runs after c.dispose (LIFO): listener gone first
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      localWriteTrigger: trigger,
      debounce: const Duration(seconds: 2),
    );
    addTearDown(c.dispose);
    c.start();

    trigger.requestDrain();
    trigger.requestDrain();
    trigger.requestDrain();
    expect(drains, 0); // still inside the debounce window

    await tester.pump(const Duration(seconds: 2));
    expect(drains, 1); // coalesced to a single drain

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('14. the debounced drain fires only after the window elapses',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose);
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      localWriteTrigger: trigger,
      debounce: const Duration(seconds: 2),
    );
    addTearDown(c.dispose);
    c.start();

    trigger.requestDrain();
    await tester.pump(const Duration(seconds: 1));
    expect(drains, 0); // not yet
    await tester.pump(const Duration(seconds: 1));
    expect(drains, 1); // window elapsed

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('15. an app resume drains immediately (D4 trigger 2)',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final c = SyncDrainCoordinator(drain: () async {
      drains++;
    });
    addTearDown(c.dispose);
    c.start();
    c.onResume();
    expect(drains, 1); // fires synchronously, no window

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('16. the ~30s foreground poll drains each interval (D4 trigger 3)',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      pollInterval: const Duration(seconds: 30),
    );
    addTearDown(c.dispose);
    c.start();
    expect(drains, 0); // start() does not drain immediately
    await tester.pump(const Duration(seconds: 30));
    expect(drains, 1);
    await tester.pump(const Duration(seconds: 30));
    expect(drains, 2); // keeps polling

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('17. dispose cancels the poll and start() is a no-op afterwards (D6)',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose);
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      localWriteTrigger: trigger,
      pollInterval: const Duration(seconds: 30),
      debounce: const Duration(seconds: 2),
    );
    addTearDown(c.dispose);
    c.start();
    c.dispose();

    await tester.pump(const Duration(seconds: 60)); // poll cancelled
    expect(drains, 0);

    c.start(); // no-op after dispose
    c.onResume();
    trigger.requestDrain();
    await tester.pump(const Duration(seconds: 5));
    expect(drains, 0); // nothing fires after dispose
  });

  testWidgets('18. stop() cancels a pending debounced drain (D6)', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose);
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      localWriteTrigger: trigger,
      debounce: const Duration(seconds: 2),
    );
    addTearDown(c.dispose);
    c.start();

    trigger.requestDrain(); // debounce armed
    c.stop(); // cancels it
    await tester.pump(const Duration(seconds: 5));
    expect(drains, 0);
  });

  testWidgets('19. the uid is the drain callback\'s, never the coordinator\'s (D6)',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    String? drainedUid;
    // The composition root binds the uid into the callback; the coordinator has
    // no uid field and never reads current auth.
    final c = SyncDrainCoordinator(drain: () async {
      drainedUid = 'uid-xyz';
    });
    addTearDown(c.dispose);
    c.start();
    c.onResume();
    expect(drainedUid, 'uid-xyz');

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('20. after stop(), start() resubscribes triggers (refused sign-out)',
      (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose);
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      localWriteTrigger: trigger,
      debounce: const Duration(seconds: 2),
    );
    addTearDown(c.dispose);
    c.start();
    c.stop();
    c.start(); // restart: sign-out refused, session continues

    trigger.requestDrain();
    await tester.pump(const Duration(seconds: 2));
    expect(drains, 1); // local-write trigger re-subscribed and fired

    c.dispose(); // proven restart; now cancel the periodic poll
  });

  testWidgets('21. notifyConnectivityRestored drains immediately (no window)', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    var urgents = 0;
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose);
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      urgentDrain: () async {
        drains++;
        urgents++;
      },
      localWriteTrigger: trigger,
      debounce: const Duration(seconds: 2),
    );
    addTearDown(c.dispose);
    c.start();

    trigger.requestDrain();
    await tester.pump(const Duration(seconds: 1));
    expect(drains, 0); // still inside the debounce window
    c.notifyConnectivityRestored();
    expect(drains, 1); // immediate, debounce bypassed
    expect(urgents, 1); // urgent (backoff-bypassing) leg

    await tester.pump(const Duration(seconds: 2));
    // The cancelled debounce must not fire a second time.
    expect(drains, 1);

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('22. drainOnStart drains once on start (fresh-launch backlog)', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    var urgents = 0;
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      urgentDrain: () async {
        drains++;
        urgents++;
      },
      drainOnStart: true,
    );
    addTearDown(c.dispose);
    c.start();
    expect(drains, 1); // immediate initial drain, not after 30 s
    expect(urgents, 1);

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('23. wakes arriving mid-drain re-fire afterwards, never lost', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final gate = Completer<void>();
    final calls = <String>[];
    final trigger = SyncTrigger();
    addTearDown(trigger.dispose);
    final c = SyncDrainCoordinator(
      drain: () async {
        calls.add('normal');
        await gate.future;
      },
      urgentDrain: () async {
        calls.add('urgent');
        await gate.future;
      },
      localWriteTrigger: trigger,
      debounce: const Duration(milliseconds: 100),
    );
    addTearDown(c.dispose);
    c.start();

    c.onResume(); // urgent flight starts, gated
    expect(calls, ['urgent']);
    trigger.requestDrain(); // normal wake mid-flight
    c.notifyConnectivityRestored(); // urgent wake mid-flight
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, ['urgent']); // still gated: no overlapping pass

    gate.complete();
    await tester.pump(const Duration(milliseconds: 200));
    // Both mid-flight wakes coalesce into exactly one follow-up, urgent
    // (an urgent wake arrived), run after the flight — never lost, never
    // overlapping.
    expect(calls, ['urgent', 'urgent']);

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('24. poll ticks use the normal drain leg', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var drains = 0;
    var urgents = 0;
    final c = SyncDrainCoordinator(
      drain: () async {
        drains++;
      },
      urgentDrain: () async {
        urgents++;
      },
      pollInterval: const Duration(seconds: 30),
    );
    addTearDown(c.dispose);
    c.start();
    expect(drains, 0);
    expect(urgents, 0);
    await tester.pump(const Duration(seconds: 30));
    expect(drains, 1); // backstop unchanged, normal leg
    expect(urgents, 0);
    c.onResume();
    expect(urgents, 1); // resume takes the urgent leg

    c.dispose(); // cancel the periodic poll before the body ends
  });

  testWidgets('25. stop() drops a mid-flight wake (sign-out safety)', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final gate = Completer<void>();
    final calls = <String>[];
    final c = SyncDrainCoordinator(
      drain: () async {
        calls.add('normal');
        await gate.future;
      },
      urgentDrain: () async {
        calls.add('urgent');
        await gate.future;
      },
    );
    addTearDown(c.dispose);
    c.start();

    c.onResume(); // gated flight
    c.notifyConnectivityRestored(); // pending wake
    c.stop(); // sign-out: nothing may run afterwards
    gate.complete();
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, ['urgent']); // no follow-up after stop
  });
}
