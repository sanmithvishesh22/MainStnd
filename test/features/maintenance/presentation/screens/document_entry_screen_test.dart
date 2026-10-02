// T-311 — DocumentEntryScreen widget tests.
//
// Real in-memory Drift database + real DocumentRepository to observe
// persistence. Bike context arrives as plain constructor values, so no
// auth providers are needed. Mirrors service_entry_screen_test.dart:
// NoSplash theme (flutter_tester shader quirk), enlarged viewport, and
// real-zone settling for drift writes.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/document_repository.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/screens/document_entry_screen.dart';

const _uid = 'uid-1';
const _bikeId = 'bike-1';

void main() {
  late AppDatabase db;
  late DocumentRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DocumentRepository(db);
  });

  tearDown(() => db.close());

  Future<void> pumpScreen(WidgetTester tester) async {
    // Taller than the default 600px test viewport so every field and
    // button is hittable without scrolling.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          documentRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: const DocumentEntryScreen(uid: _uid, bikeId: _bikeId),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterNumber(WidgetTester tester, String number) async {
    await tester.enterText(find.byType(TextField).at(0), number);
  }

  /// Taps Save and settles across zones (see service_entry_screen_test):
  /// drift writes complete in the real zone; no trailing pumpAndSettle
  /// because success keeps the busy spinner (the test home route, unlike
  /// the production pushed route, cannot pop).
  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save document'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump();
  }

  testWidgets('renders the document form', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Add document'), findsWidgets);
    expect(find.text('Document number (exactly as printed)'), findsOneWidget);
    expect(find.text('Save document'), findsOneWidget);
  });

  testWidgets('empty number blocks submission', (tester) async {
    await pumpScreen(tester);

    await enterNumber(tester, '   ');
    await tapSave(tester);

    expect(
      find.text('Enter the document number exactly as printed.'),
      findsOneWidget,
    );
    expect(await db.select(db.riderDocuments).get(), isEmpty);
  });

  testWidgets('insurance without a claim number is blocked', (tester) async {
    await pumpScreen(tester);

    // Default type is insurance.
    await enterNumber(tester, 'POL 1');
    await tapSave(tester);

    expect(
      find.text('Enter the insurance claim number exactly as printed.'),
      findsOneWidget,
    );
    expect(await db.select(db.riderDocuments).get(), isEmpty);
  });

  testWidgets('valid PUC save persists exactly and queues', (tester) async {
    await pumpScreen(tester);

    // Switch to PUC (no claim number needed).
    await tester.tap(find.text('Insurance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pollution Certificate (PUC)').last);
    await tester.pumpAndSettle();

    await enterNumber(tester, 'PUC 12-AB 3456');
    await tapSave(tester);

    final rows = await db.select(db.riderDocuments).get();
    expect(rows, hasLength(1));
    expect(rows.single.docType, 'puc');
    expect(rows.single.docNumber, 'PUC 12-AB 3456');
    expect(rows.single.pendingSync, isTrue);
    expect(
      find.text('Document saved — it will sync when back online.'),
      findsOneWidget,
    );
    final queue = await db.select(db.syncQueueEntries).get();
    expect(queue, hasLength(1));
    expect(queue.single.entityType, 'document');
  });
}
