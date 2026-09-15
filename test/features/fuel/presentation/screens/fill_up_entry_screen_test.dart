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

  // Pumps the screen with the fuel seams overridden. Bike context arrives as
  // a plain constructor value from the composition root (Rules.md Section 8),
  // so no Auth/Maintenance providers are watched or overridden here.
  Future<void> pumpScreen(
    WidgetTester tester, {
    FuelOcrSuggestions ocrResult = FuelOcrSuggestions.empty,
    String? pickPath = '/fake/receipt.jpg',
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fillUpRepositoryProvider.overrideWithValue(repo),
          fuelOcrServiceProvider.overrideWithValue(_FakeOcrService(ocrResult)),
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
          home: const FillUpEntryScreen(uid: _uid, bikeId: 'bike-1'),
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
    await tester.ensureVisible(find.text('Save fill-up'));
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
}
