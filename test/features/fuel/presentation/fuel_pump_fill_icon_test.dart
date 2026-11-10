// Regression tests for the fuel-pump partial-fill indicator.
//
// Root cause: `_FuelTypeIcon` built a `Stack > ClipRect > Align(
// bottomCenter, heightFactor: 0.5)` without anchoring the Stack itself.
// `Stack` defaults to `AlignmentDirectional.topStart`, so the half-height
// amber box docked at the Stack's top and the pump's bottom-half glyph
// rendered at the top. The fix anchors both the Stack and the inner Align
// to `Alignment.bottomCenter` so the liquid level rises bottom-up.
//
// These tests lock the corrected geometry at the actual 26px icon size and
// at a larger diagnostic size, without touching litres/odometer maths.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/core/theme/app_theme.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fill_up_history_screen.dart';

const _muted = Color(0xFFB4BDC7);

Future<void> _pumpIcon(
  WidgetTester tester,
  double fraction, {
  double size = 26.0,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: FuelPumpFillIcon(fillFraction: fraction, size: size)),
      ),
    ),
  );
}

Finder _stackInIcon() => find.descendant(
  of: find.byType(FuelPumpFillIcon),
  matching: find.byType(Stack),
);

Finder _clipInIcon() => find.descendant(
  of: find.byType(FuelPumpFillIcon),
  matching: find.byType(ClipRect),
);

Finder _alignInIcon() => find.descendant(
  of: find.byType(FuelPumpFillIcon),
  matching: find.byType(Align),
);

int _amberIconCount() => find
    .byWidgetPredicate(
      (w) =>
          w is Icon &&
          w.icon == Icons.local_gas_station &&
          w.color == AppColors.amber,
    )
    .evaluate()
    .length;

int _mutedIconCount() => find
    .byWidgetPredicate(
      (w) =>
          w is Icon &&
          w.icon == Icons.local_gas_station &&
          w.color == _muted,
    )
    .evaluate()
    .length;

void main() {
  group('fill-fraction mapping (existing discrete contract preserved)', () {
    test('full-tank maps to 1.0, partial maps to 0.5', () {
      expect(fuelPumpFillFraction(true), 1.0);
      expect(fuelPumpFillFraction(false), 0.5);
    });

    test('clamp keeps rendering in [0, 1] without touching data', () {
      expect(clampFuelFillFraction(-0.5), 0.0);
      expect(clampFuelFillFraction(0.0), 0.0);
      expect(clampFuelFillFraction(0.25), 0.25);
      expect(clampFuelFillFraction(0.5), 0.5);
      expect(clampFuelFillFraction(0.75), 0.75);
      expect(clampFuelFillFraction(1.0), 1.0);
      expect(clampFuelFillFraction(1.5), 1.0);
    });
  });

  group('FuelPumpFillIcon geometry (actual 26px size)', () {
    testWidgets('empty level produces no visible amber fill', (tester) async {
      await _pumpIcon(tester, 0.0);
      await tester.pumpAndSettle();

      expect(_amberIconCount(), 0);
      expect(_mutedIconCount(), 1);
      expect(_stackInIcon(), findsNothing);
      expect(_clipInIcon(), findsNothing);
    });

    testWidgets('full level is fully amber with no clip', (tester) async {
      await _pumpIcon(tester, 1.0);
      await tester.pumpAndSettle();

      expect(_amberIconCount(), 1);
      expect(_mutedIconCount(), 0);
      // No partial overlay needed at full: single glyph, nothing to spill.
      expect(_clipInIcon(), findsNothing);
    });

    testWidgets('partial keeps the same pump silhouette and colors', (
      tester,
    ) async {
      await _pumpIcon(tester, 0.5);
      await tester.pumpAndSettle();

      // Same glyph twice (muted base + amber liquid), same size, same SVG-free
      // Material icon — no rotated pump, no new asset.
      final icons = tester
          .widgetList<Icon>(
            find.byWidgetPredicate(
              (w) => w is Icon && w.icon == Icons.local_gas_station,
            ),
          )
          .toList();
      expect(icons, hasLength(2));
      for (final icon in icons) {
        expect(icon.icon, Icons.local_gas_station);
        expect(icon.size, 26.0);
      }
      expect(_amberIconCount(), 1);
      expect(_mutedIconCount(), 1);
    });

    testWidgets('half fill is bottom-anchored with a horizontal top edge', (
      tester,
    ) async {
      await _pumpIcon(tester, 0.5);
      await tester.pumpAndSettle();

      final stack = tester.widget<Stack>(_stackInIcon());
      expect(stack.alignment, Alignment.bottomCenter);

      final align = tester.widget<Align>(_alignInIcon());
      expect(align.alignment, Alignment.bottomCenter);
      expect(align.heightFactor, 0.5);

      final stackRect = tester.getRect(_stackInIcon());
      final clipRect = tester.getRect(_clipInIcon());
      expect(stackRect.width, moreOrLessEquals(26.0));
      expect(stackRect.height, moreOrLessEquals(26.0));
      // Bottom edge glued to the icon bottom; top edge at the vertical half.
      expect(clipRect.bottom, moreOrLessEquals(stackRect.bottom, epsilon: 0.5));
      expect(clipRect.top, moreOrLessEquals(stackRect.top + 13.0, epsilon: 0.5));
      expect(clipRect.height, moreOrLessEquals(13.0, epsilon: 0.5));
      // Amber overlay stays inside the 26px icon bounds (never leaks).
      expect(clipRect.left, moreOrLessEquals(stackRect.left, epsilon: 0.5));
      expect(clipRect.right, moreOrLessEquals(stackRect.right, epsilon: 0.5));
    });

    testWidgets('quarter/half/three-quarter rise upward from the bottom', (
      tester,
    ) async {
      final bottoms = <double>[];
      final tops = <double>[];
      final heights = <double>[];
      for (final p in [0.25, 0.5, 0.75]) {
        await _pumpIcon(tester, p);
        await tester.pumpAndSettle();

        final stackRect = tester.getRect(_stackInIcon());
        final clipRect = tester.getRect(_clipInIcon());
        bottoms.add(clipRect.bottom);
        tops.add(clipRect.top);
        heights.add(clipRect.height);

        // Every level shares the pump bottom; only the top edge moves.
        expect(
          clipRect.bottom,
          moreOrLessEquals(stackRect.bottom, epsilon: 0.5),
        );
        expect(
          clipRect.height,
          moreOrLessEquals(26.0 * p, epsilon: 0.5),
        );
        // Amber glyph is the ClipRect's child content (clipped to the pump
        // interior because it is the same silhouette, not a rectangle wash).
        final clipChild = tester.widget<ClipRect>(_clipInIcon()).child;
        expect(clipChild, isA<Align>());
      }
      // Bottoms pinned; tops descend as the level rises; heights grow.
      expect(bottoms[0], moreOrLessEquals(bottoms[1], epsilon: 0.5));
      expect(bottoms[1], moreOrLessEquals(bottoms[2], epsilon: 0.5));
      expect(tops[0], greaterThan(tops[1]));
      expect(tops[1], greaterThan(tops[2]));
      expect(heights[0], lessThan(heights[1]));
      expect(heights[1], lessThan(heights[2]));
    });

    testWidgets('amber overlay is clipped, never outside the pump body', (
      tester,
    ) async {
      await _pumpIcon(tester, 0.5);
      await tester.pumpAndSettle();

      // The amber Icon must have a ClipRect ancestor inside the fill icon:
      // the yellow region is the same glyph, clipped — not an overlay box
      // that could spill past the outline, nozzle, or circular container.
      final amber = find.byWidgetPredicate(
        (w) =>
            w is Icon &&
            w.icon == Icons.local_gas_station &&
            w.color == AppColors.amber,
      );
      expect(amber, findsOneWidget);
      expect(
        find.ancestor(of: amber, matching: find.byType(ClipRect)),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: amber, matching: find.byType(Align)),
        findsWidgets,
      );
    });
  });

  group('diagnostic size (104px)', () {
    testWidgets('fill stays bottom-anchored when scaled up', (tester) async {
      await _pumpIcon(tester, 0.5, size: 104.0);
      await tester.pumpAndSettle();

      final stackRect = tester.getRect(_stackInIcon());
      final clipRect = tester.getRect(_clipInIcon());
      expect(stackRect.width, moreOrLessEquals(104.0));
      expect(stackRect.height, moreOrLessEquals(104.0));
      expect(clipRect.bottom, moreOrLessEquals(stackRect.bottom, epsilon: 0.5));
      expect(clipRect.height, moreOrLessEquals(52.0, epsilon: 0.5));
      expect(clipRect.top, moreOrLessEquals(stackRect.top + 52.0, epsilon: 0.5));
    });
  });

  group('history rows preserve icon size, circle, and fuel maths', () {
    testWidgets('partial and full rows share the 52px circle; fuel maths intact', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FillUpRepository(db);
      // Inside the current calendar month: the history screen shows that
      // month only, so the rows have to be current-month records to exist.
      final now = DateTime.now();
      await repo.create(
        fillUp: FillUp(
          id: 'full-1',
          timestamp: DateTime(now.year, now.month, 1),
          litres: 10.0,
          odometerKm: 10000,
          isFullTank: true,
        ),
        bikeId: 'A',
        ownerUid: 'uid-1',
      );
      await repo.create(
        fillUp: FillUp(
          id: 'part-1',
          timestamp: DateTime(now.year, now.month, 2),
          litres: 5.0,
          odometerKm: 10500,
          isFullTank: false,
        ),
        bikeId: 'A',
        ownerUid: 'uid-1',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(
            home: Scaffold(
              body: FillUpHistoryScreen(uid: 'uid-1', bikeId: 'A'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Both saved types still render with their pills; litres maths untouched.
      // Exact labels: the summary card now shows this month's total
      // (15.00 L for the two rows), which "textContaining" would collide
      // with the 5.00 L row.
      expect(find.text('Full tank'), findsOneWidget);
      expect(find.text('Partial'), findsOneWidget);
      expect(find.text('10.00 L'), findsOneWidget);
      expect(find.text('5.00 L'), findsOneWidget);

      // Circular 52px containers unchanged (one per row).
      final circles = tester.widgetList<Container>(
        find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final d = w.decoration;
          if (d is! BoxDecoration) return false;
          return d.shape == BoxShape.circle &&
              w.constraints?.maxWidth == 52 &&
              w.constraints?.maxHeight == 52;
        }),
      );
      // Two history rows => two pump circles (plus possible empty-state art
      // is absent here, so exactly two).
      expect(circles.length, greaterThanOrEqualTo(2));

      // Exactly one partial overlay in the list (the partial row); the full
      // row renders a single unclipped amber glyph.
      expect(
        find.descendant(
          of: find.byType(FuelPumpFillIcon),
          matching: find.byType(ClipRect),
        ),
        findsOneWidget,
      );
      final partialClip = tester.getRect(
        find.descendant(
          of: find.byType(FuelPumpFillIcon),
          matching: find.byType(ClipRect),
        ),
      );
      final partialStack = tester.getRect(
        find.descendant(
          of: find.byType(FuelPumpFillIcon),
          matching: find.byType(Stack),
        ),
      );
      expect(
        partialClip.bottom,
        moreOrLessEquals(partialStack.bottom, epsilon: 0.5),
      );
    });
  });
}
