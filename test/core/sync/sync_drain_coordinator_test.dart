// T-201 — foreground drain trigger coordination tests (D4/D6).
//
// The coordinator is pure timers + an injected callback, so fake time via
// tester.pump drives all three triggers deterministically with no real delay
// and no fake_async import (which is only a transitive dependency). Every test
// that start()s the coordinator cancels its timers in-body before returning:
// the binding's "Timer still pending" check runs when the body's fake-async
// zone unwinds, before any addTearDown fires, so a teardown-only cleanup would
// be too late for the periodic poll.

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
}
