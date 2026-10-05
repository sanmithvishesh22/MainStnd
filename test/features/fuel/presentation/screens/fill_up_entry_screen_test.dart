// Widget tests for the Phase 2 fill-up entry screen.
//
// Convention (matches the rest of this repo — see fill_up_repository_test.dart):
// no mocking package. We use a real in-memory Drift database + real
// FillUpRepository to observe persistence, and hand-written fakes for the two
// seams the screen reads: the receipt image picker and the OCR service (via the
// FuelTextRecognizer port). Everything is injected with ProviderScope overrides.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/fuel/data/fill_up_repository.dart';
import 'package:mainstnd/features/fuel/domain/ocr/fuel_ocr_service.dart';
import 'package:mainstnd/features/fuel/domain/ocr/ocr_suggestions.dart';
import 'package:mainstnd/features/fuel/domain/ocr/recognized_text.dart';
import 'package:mainstnd/features/fuel/presentation/providers/fuel_providers.dart';
import 'package:mainstnd/features/fuel/presentation/screens/fill_up_entry_screen.dart';

const _uid = 'uid-1';

/// Returns canned suggestions, bypassing ML Kit. Built on a no-op recognizer so
/// it satisfies the concrete FuelOcrService constructor without any platform.
class _FakeOcrService extends FuelOcrService {
  _FakeOcrService(this._result) : super(_NoopRecognizer());
  final FuelOcrSuggestions _result;

  @override
  Future<FuelOcrSuggestions> processPhoto({
    required String imagePath,
    required FuelPhotoType type,
  }) async => _result;
}

class _NoopRecognizer implements FuelTextRecognizer {
  @override
  Future<RecognizedText> recognize(String imagePath) async =>
      const RecognizedText([]);

  @override
  Future<void> dispose() async {}
}

void main() {
  late AppDatabase db;
  late FillUpRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = FillUpRepository(db);
  });

  tearDown(() => db.close());

  Future<int> fillUpCount() async => (await db.select(db.fillUps).get()).length;

  Future<void> waitForRows(WidgetTester tester, int count) async {
    for (var i = 0; i < 20 && await fillUpCount() != count; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
    }
  }

  // Pumps the screen with the fuel seams overridden. Bike context arrives as
  // a plain constructor value from the composition root (Rules.md Section 8),
  // so no Auth/Maintenance providers are watched or overridden here.
  Future<void> pumpScreen(
    WidgetTester tester, {
    FuelOcrSuggestions ocrResult = FuelOcrSuggestions.empty,
    String? pickPath = '/fake/receipt.jpg',
    String bikeId = 'bike-1',
    List<Bike>? bikes,
    String? defaultBikeId,
    FuelOcrService? ocrService,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fillUpRepositoryProvider.overrideWithValue(repo),
          fuelOcrServiceProvider.overrideWithValue(
            ocrService ?? _FakeOcrService(ocrResult),
          ),
          receiptImagePickerProvider.overrideWithValue(() async => pickPath),
        ],
        child: MaterialApp(
          // TEST-ONLY: NoSplash avoids loading shaders/ink_sparkle.frag in
          // flutter_tester (its SkSL backend has no usable runtime stage for
          // that Vulkan-only bundle, so the first Material splash paint
          // throws). NoSplash paints nothing, so real tester.tap gestures
          // still exercise hit-testing and the production onPressed closures
          // with no production change.
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: FillUpEntryScreen(
            uid: _uid,
            bikeId: bikeId,
            bikes: bikes,
            defaultBikeId: defaultBikeId,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> enterValidManualEntry(WidgetTester tester) async {
    await tester.enterText(find.byKey(const Key('odometerField')), '5000');
    await tester.enterText(find.byKey(const Key('litresField')), '10.5');
    await tester.pump();
  }

  Future<void> tapSaveFillUp(WidgetTester tester) async {
    // The form scrolls on short viewports (and grows with the bike
    // selector/OCR banner): bring the button into view exactly as a user
    // would. Scan snackbars overlay the lower form, so dismiss any current
    // one directly — otherwise the tap lands on the snackbar instead of the
    // button (snackbar timers do not reliably expire under fake time).
    await tester.scrollUntilVisible(
      find.text('Save fill-up'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final ctx = tester.element(find.text('Save fill-up'));
    ScaffoldMessenger.of(ctx).hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save fill-up'));
    await tester.pump();
  }

  testWidgets('renders the manual entry form', (tester) async {
    await pumpScreen(tester);

    expect(find.text('New fill-up'), findsOneWidget);
    expect(find.byKey(const Key('odometerField')), findsOneWidget);
    expect(find.byKey(const Key('litresField')), findsOneWidget);
    expect(find.byKey(const Key('costField')), findsOneWidget);
    expect(find.text('Scan receipt'), findsOneWidget);
    expect(find.text('Save fill-up'), findsOneWidget);
  });

  testWidgets('manual entry drives the confirmation with the entered values', (
    tester,
  ) async {
    await pumpScreen(tester);
    await enterValidManualEntry(tester);
    await tapSaveFillUp(tester);

    expect(find.text('Confirm fill-up'), findsOneWidget);
    expect(find.textContaining('5000 km'), findsOneWidget);
    expect(find.textContaining('10.50'), findsOneWidget);
  });

  testWidgets('OCR suggestions populate editable fields', (tester) async {
    const suggestions = FuelOcrSuggestions(
      odometerKm: FieldSuggestion(
        value: 15000,
        confidence: 0.9,
        source: FuelPhotoType.receipt,
      ),
      litres: FieldSuggestion(
        value: 12.5,
        confidence: 0.9,
        source: FuelPhotoType.receipt,
      ),
      cost: FieldSuggestion(
        value: 1200.0,
        confidence: 0.9,
        source: FuelPhotoType.receipt,
      ),
    );
    await pumpScreen(tester, ocrResult: suggestions);

    await tester.tap(find.text('Scan receipt'));
    await tester.pump(); // run the async pick + OCR
    await tester.pump();

    expect(find.text('15000'), findsOneWidget);
    expect(find.text('12.5'), findsOneWidget);
    expect(find.text('1200'), findsOneWidget);

    // Still editable: the rider can override a populated field.
    await tester.enterText(find.byKey(const Key('odometerField')), '16000');
    await tester.pump();
    expect(find.text('16000'), findsOneWidget);
  });

  testWidgets('confirmation dialog appears before any persistence', (
    tester,
  ) async {
    await pumpScreen(tester);
    await enterValidManualEntry(tester);
    await tapSaveFillUp(tester);

    expect(find.text('Confirm fill-up'), findsOneWidget);
    expect(await fillUpCount(), 0); // nothing written yet
  });

  testWidgets('cancelling the confirmation persists nothing', (tester) async {
    await pumpScreen(tester);
    await enterValidManualEntry(tester);
    await tapSaveFillUp(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pump();

    expect(find.text('Confirm fill-up'), findsNothing);
    expect(await fillUpCount(), 0);
  });

  testWidgets('confirming invokes the repository create path', (tester) async {
    await pumpScreen(tester);
    await enterValidManualEntry(tester);
    await tapSaveFillUp(tester);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // TEST-ONLY wait: this test uses the REAL FillUpRepository over a REAL
    // Drift NativeDatabase.memory(), whose write round-trips a background
    // isolate on wall-clock time with no scheduled test frames, so the first
    // pumpAndSettle can return while the write is still in flight — asserting
    // immediately races the write (and the late write then fires UI callbacks
    // after teardown, breaking the runner channel). Each round yields
    // wall-clock time via a delay-only runAsync, then re-checks; all DB reads
    // stay outside runAsync. Bounded (20 x 200ms); exits early once the row
    // lands. Production and the assertions below are unchanged.
    for (var i = 0; i < 20 && await fillUpCount() == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
    }
    await tester.pumpAndSettle();

    final rows = await db.select(db.fillUps).get();
    expect(rows, hasLength(1));
    expect(rows.single.odometerKm, 5000);
    expect(rows.single.litres, 10.5);
    expect(rows.single.pendingSync, isTrue);
  });

  testWidgets('empty/unusable OCR leaves the manual form usable', (
    tester,
  ) async {
    await pumpScreen(tester, ocrResult: FuelOcrSuggestions.empty);

    await tester.tap(find.text('Scan receipt'));
    await tester.pump();
    await tester.pump();

    // No error dialog; the form is still usable for manual entry + save.
    expect(find.text('Confirm fill-up'), findsNothing);
    await enterValidManualEntry(tester);
    await tapSaveFillUp(tester);
    expect(find.text('Confirm fill-up'), findsOneWidget);
  });

  // ---------------------------------------------------------------------------
  // In-screen bike selector. The bike list arrives as plain constructor
  // values (Rules.md Section 8); selection is local to this fill-up and
  // never persists the default.
  // ---------------------------------------------------------------------------
  group('bike selector', () {
    Bike bike(String id, String reg, [BikeStatus status = BikeStatus.active]) =>
        Bike(
          bikeId: id,
          vehicleId: 'vehicle-$id',
          currentOdometer: 1000,
          registrationNumber: reg,
          status: status,
        );

    List<Bike> twoBikes() => [bike('bike-1', 'REG-ONE'), bike('bike-2', 'REG-TWO')];

    Future<void> pumpWithBikes(
      WidgetTester tester, {
      String bikeId = 'bike-2',
      String? defaultBikeId = 'bike-2',
    }) =>
        pumpScreen(
          tester,
          bikeId: bikeId,
          bikes: twoBikes(),
          defaultBikeId: defaultBikeId,
        );

    testWidgets('displays the active/default bike', (tester) async {
      await pumpWithBikes(tester);

      expect(find.text('Bike'), findsOneWidget);
      // Initial selection resolves from the composition-provided bikeId.
      expect(find.text('REG-TWO'), findsOneWidget);
    });

    testWidgets('no bike list means no selector (historical behavior)', (
      tester,
    ) async {
      await pumpScreen(tester);

      expect(find.text('Bike'), findsNothing);
      expect(find.text('Save fill-up'), findsOneWidget);
    });

    testWidgets('selector lists available bikes with default marked', (
      tester,
    ) async {
      await pumpWithBikes(tester);

      await tester.tap(find.text('REG-TWO'));
      await tester.pumpAndSettle();

      expect(find.text('Select bike'), findsOneWidget);
      expect(find.text('REG-ONE'), findsWidgets);
      expect(find.text('Default'), findsOneWidget);
    });

    testWidgets('selecting another bike updates the displayed selection', (
      tester,
    ) async {
      await pumpWithBikes(tester);

      await tester.tap(find.text('REG-TWO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('REG-ONE'));
      await tester.pumpAndSettle();

      // Sheet closed, form now targets bike-1.
      expect(find.text('Select bike'), findsNothing);
      expect(find.text('REG-ONE'), findsOneWidget);
    });

    testWidgets('saving persists against the newly selected bikeId', (
      tester,
    ) async {
      await pumpWithBikes(tester);

      await tester.tap(find.text('REG-TWO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('REG-ONE'));
      await tester.pumpAndSettle();

      await enterValidManualEntry(tester);
      await tapSaveFillUp(tester);
      expect(find.text('Confirm fill-up'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await waitForRows(tester, 1);

      final forOne = await repo.readByBike('bike-1');
      final forTwo = await repo.readByBike('bike-2');
      // Exactly one fill-up, attributed to the selected bike only.
      expect(forOne, hasLength(1));
      expect(forOne.single.odometerKm, 5000);
      expect(forTwo, isEmpty);
    });

    testWidgets('sold bikes are absent from the selector', (tester) async {
      await pumpScreen(
        tester,
        bikeId: 'bike-1',
        bikes: [
          bike('bike-1', 'REG-ONE'),
          bike('bike-S', 'REG-SOLD', BikeStatus.sold),
        ],
        defaultBikeId: 'bike-1',
      );

      await tester.tap(find.text('REG-ONE'));
      await tester.pumpAndSettle();

      expect(find.text('Select bike'), findsOneWidget);
      expect(find.text('REG-ONE'), findsWidgets);
      expect(find.textContaining('REG-SOLD'), findsNothing);
    });

    testWidgets('sold initial bike falls back to an eligible bike', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        bikeId: 'bike-S',
        bikes: [
          bike('bike-S', 'REG-SOLD', BikeStatus.sold),
          bike('bike-2', 'REG-TWO'),
        ],
        defaultBikeId: 'bike-S',
      );

      // Display and save target the eligible bike, never the sold one.
      expect(find.text('REG-TWO'), findsOneWidget);

      await enterValidManualEntry(tester);
      await tapSaveFillUp(tester);
      expect(find.text('Confirm fill-up'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await waitForRows(tester, 1);

      expect(await repo.readByBike('bike-2'), hasLength(1));
      expect(await repo.readByBike('bike-S'), isEmpty);
    });

    testWidgets('all sold leaves no save target and blocks saving', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        bikeId: 'bike-S',
        bikes: [bike('bike-S', 'REG-SOLD', BikeStatus.sold)],
        defaultBikeId: 'bike-S',
      );

      expect(
        find.text('No active bike available. Sold bikes cannot take fill-ups.'),
        findsOneWidget,
      );

      await enterValidManualEntry(tester);
      await tapSaveFillUp(tester);
      // Save is disabled: no confirm dialog, nothing persisted.
      expect(find.text('Confirm fill-up'), findsNothing);
      expect(await fillUpCount(), 0);
    });
  });

  // ---------------------------------------------------------------------------
  // OCR auto-fill workflow: scan → populate → review/edit → explicit save.
  // Never auto-saves; failures leave the form intact with a clear message.
  // ---------------------------------------------------------------------------
  group('ocr auto-fill workflow', () {
    FuelOcrSuggestions suggestions({
      int? odo,
      double? litres,
      double? cost,
      DateTime? date,
    }) =>
        FuelOcrSuggestions(
          odometerKm: odo == null
              ? null
              : FieldSuggestion(
                  value: odo,
                  confidence: 0.9,
                  source: FuelPhotoType.receipt,
                ),
          litres: litres == null
              ? null
              : FieldSuggestion(
                  value: litres,
                  confidence: 0.9,
                  source: FuelPhotoType.receipt,
                ),
          cost: cost == null
              ? null
              : FieldSuggestion(
                  value: cost,
                  confidence: 0.9,
                  source: FuelPhotoType.receipt,
                ),
          date: date == null
              ? null
              : FieldSuggestion(
                  value: date,
                  confidence: 0.9,
                  source: FuelPhotoType.receipt,
                ),
        );

    Future<void> scan(WidgetTester tester) async {
      await tester.tap(find.text('Scan receipt'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('extracted odometer populates the odometer field', (
      tester,
    ) async {
      await pumpScreen(tester, ocrResult: suggestions(odo: 15230));
      await scan(tester);

      expect(find.text('15230'), findsOneWidget);
      expect(find.text('Filled from receipt — please review.'), findsOneWidget);
    });

    testWidgets('extracted litres populate the litres field', (tester) async {
      await pumpScreen(tester, ocrResult: suggestions(litres: 8.42));
      await scan(tester);

      expect(find.text('8.42'), findsOneWidget);
    });

    testWidgets('extracted cost populates the cost field', (tester) async {
      await pumpScreen(tester, ocrResult: suggestions(cost: 812.0));
      await scan(tester);

      expect(find.text('812'), findsOneWidget);
    });

    testWidgets('all extracted fields populate together, date flows to save', (
      tester,
    ) async {
      final date = DateTime(2026, 9, 27, 10, 30);
      await pumpScreen(
        tester,
        ocrResult: suggestions(odo: 15230, litres: 8.42, cost: 812.0, date: date),
      );
      await scan(tester);

      expect(find.text('15230'), findsOneWidget);
      expect(find.text('8.42'), findsOneWidget);
      expect(find.text('812'), findsOneWidget);

      await tapSaveFillUp(tester);
      expect(find.text('Confirm fill-up'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await waitForRows(tester, 1);

      final rows = await db.select(db.fillUps).get();
      expect(rows.single.timestamp, date);
    });

    testWidgets('missing field stays editable while others populate', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        ocrResult: suggestions(odo: 15230, litres: 8.42),
      );
      await scan(tester);

      expect(find.text('15230'), findsOneWidget);
      expect(find.text('8.42'), findsOneWidget);

      // Cost was not recognized: still empty and manually editable.
      await tester.enterText(find.byKey(const Key('costField')), '900');
      await tester.pump();
      expect(find.text('900'), findsOneWidget);
    });

    testWidgets('OCR does not change the selected bike', (tester) async {
      Bike bike(String id, String reg) => Bike(
            bikeId: id,
            vehicleId: 'vehicle-$id',
            currentOdometer: 1000,
            registrationNumber: reg,
          );
      await pumpScreen(
        tester,
        bikeId: 'bike-1',
        bikes: [bike('bike-1', 'REG-ONE'), bike('bike-2', 'REG-TWO')],
        defaultBikeId: 'bike-1',
        ocrResult: suggestions(odo: 15230, litres: 8.42),
      );
      await scan(tester);

      expect(find.text('REG-ONE'), findsOneWidget);
    });

    testWidgets('OCR never automatically saves', (tester) async {
      await pumpScreen(
        tester,
        ocrResult: suggestions(odo: 15230, litres: 8.42, cost: 812.0),
      );
      await scan(tester);

      expect(find.text('15230'), findsOneWidget);
      expect(await fillUpCount(), 0);
    });

    testWidgets('user can edit an OCR-populated field', (tester) async {
      await pumpScreen(tester, ocrResult: suggestions(odo: 15230));
      await scan(tester);
      expect(find.text('15230'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('odometerField')), '15240');
      await tester.pump();
      expect(find.text('15240'), findsOneWidget);
      expect(find.text('15230'), findsNothing);
    });

    testWidgets('engine failure keeps form state with a clear error', (
      tester,
    ) async {
      await pumpScreen(tester, ocrService: FuelOcrService(_ThrowingRecognizer()));

      // Pre-existing manual content must survive the failed scan.
      await tester.enterText(find.byKey(const Key('odometerField')), '5000');
      await tester.pump();

      await scan(tester);

      expect(find.text('5000'), findsOneWidget);
      expect(
        find.text('Could not run text recognition. Enter the fill-up manually.'),
        findsOneWidget,
      );
      expect(await fillUpCount(), 0);
    });

    testWidgets('unrecognized receipt keeps the form with guidance', (
      tester,
    ) async {
      await pumpScreen(tester, ocrResult: FuelOcrSuggestions.empty);

      await tester.enterText(find.byKey(const Key('litresField')), '10.5');
      await tester.pump();
      await scan(tester);

      expect(find.text('10.5'), findsOneWidget);
      expect(
        find.text('No receipt details recognized. Enter the fill-up manually.'),
        findsOneWidget,
      );
      expect(await fillUpCount(), 0);
    });
  });
}

class _ThrowingRecognizer implements FuelTextRecognizer {
  @override
  Future<RecognizedText> recognize(String imagePath) =>
      throw StateError('engine down');

  @override
  Future<void> dispose() async {}
}
