// T-104 Sections 11 and 12 -- the capture, and its two legal mutations.
//
// The last two tests go around the generated code on purpose: the Dart API
// cannot express an unresolved capture that carries a vehicleId, so proving the
// database itself refuses one needs raw SQL. That is the same technique
// app_database_test.dart uses for the cost-tier NOT NULL constraint.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/unresolved_capture_repository.dart';

void main() {
  late AppDatabase db;
  late UnresolvedCaptureRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = UnresolvedCaptureRepository(db);
  });

  tearDown(() => db.close());

  Future<int> createCapture({
    String brand = 'KTM',
    String model = 'Adventure 390',
    String variant = 'Standard',
    String? requestedVariant,
    int selectedYear = 2024,
    double? displacement,
  }) {
    return repository.create(
      brand: brand,
      model: model,
      variant: variant,
      requestedVariant: requestedVariant,
      selectedYear: selectedYear,
      displacement: displacement,
    );
  }

  test('a capture stores the selection with no vehicleId', () async {
    final int id = await createCapture(displacement: 373.2);

    final UnresolvedBikeCaptureRow row = (await repository.find(id))!;
    expect(row.brand, 'KTM');
    expect(row.model, 'Adventure 390');
    expect(row.variant, 'Standard');
    expect(row.requestedVariant, isNull);
    expect(row.selectedYear, 2024);
    expect(row.displacement, 373.2);
    expect(row.status, captureStatusUnresolved);
    expect(row.vehicleId, isNull);
    expect(row.resolvedAt, isNull);
  });

  test('a brand the catalog never carried is preserved, not nulled', () async {
    final int id = await createCapture(brand: 'Ola', model: 'Roadster X');

    final UnresolvedBikeCaptureRow row = (await repository.find(id))!;
    expect(row.brand, 'Ola');
    expect(row.model, 'Roadster X');
  });

  test('requestedVariant is stored only when the fallback fired', () async {
    final int withFallback = await createCapture(requestedVariant: 'Touring');
    final int without = await createCapture();

    expect((await repository.find(withFallback))!.requestedVariant, 'Touring');
    expect((await repository.find(without))!.requestedVariant, isNull);
  });

  test('"I don\'t know" is stored as a null displacement', () async {
    final int id = await createCapture();

    expect((await repository.find(id))!.displacement, isNull);
  });

  test('all() returns every capture', () async {
    await createCapture();
    await createCapture(model: 'Duke 250');

    expect(await repository.all(), hasLength(2));
  });

  // T-110's Phase 1 predicate. Four cases, because "any row" and "any
  // unresolved row" differ exactly once a capture is resolved.
  group('hasUnresolved', () {
    test('is false on an empty table', () async {
      expect(await repository.hasUnresolved(), isFalse);
    });

    test('is true while a capture is unresolved', () async {
      await createCapture();

      expect(await repository.hasUnresolved(), isTrue);
    });

    test('is false once every capture is resolved', () async {
      final int id = await createCapture();
      await repository.markResolved(
        captureId: id,
        vehicleId: 'ktm_adventure_390',
        resolvedAt: DateTime(2026, 9, 6),
      );

      expect(await repository.hasUnresolved(), isFalse);
      // The row is still there -- resolved, not deleted.
      expect(await repository.all(), hasLength(1));
    });

    test('is true when one of several is still unresolved', () async {
      final int resolved = await createCapture();
      await createCapture(model: 'Duke 250');
      await repository.markResolved(
        captureId: resolved,
        vehicleId: 'ktm_adventure_390',
        resolvedAt: DateTime(2026, 9, 6),
      );

      expect(await repository.hasUnresolved(), isTrue);
    });

    test('asking does not change the answer', () async {
      await createCapture();

      await repository.hasUnresolved();
      final List<UnresolvedBikeCaptureRow> rows = await repository.all();

      expect(rows, hasLength(1));
      expect(rows.single.status, captureStatusUnresolved);
      expect(rows.single.vehicleId, isNull);
      expect(rows.single.resolvedAt, isNull);
    });
  });

  test('markResolved keeps the same row and every original field', () async {
    final int id = await createCapture(
      requestedVariant: 'Touring',
      displacement: 373.2,
    );
    final DateTime resolvedAt = DateTime(2026, 9, 5, 11, 30);

    await repository.markResolved(
      captureId: id,
      vehicleId: 'ktm_adventure_390',
      resolvedAt: resolvedAt,
    );

    final List<UnresolvedBikeCaptureRow> rows = await repository.all();
    // No replacement row, here or anywhere.
    expect(rows, hasLength(1));
    final UnresolvedBikeCaptureRow row = rows.single;
    expect(row.id, id);
    expect(row.status, captureStatusResolved);
    expect(row.vehicleId, 'ktm_adventure_390');
    expect(row.resolvedAt, resolvedAt);
    expect(row.brand, 'KTM');
    expect(row.model, 'Adventure 390');
    expect(row.variant, 'Standard');
    expect(row.requestedVariant, 'Touring');
    expect(row.selectedYear, 2024);
    expect(row.displacement, 373.2);
  });

  test('a resolved capture stays resolved', () async {
    final int id = await createCapture();
    await repository.markResolved(
      captureId: id,
      vehicleId: 'ktm_adventure_390',
      resolvedAt: DateTime(2026, 9, 5),
    );

    // Section 12: a later catalog refresh cannot re-resolve it, because the
    // second attempt is refused outright.
    await expectLater(
      repository.markResolved(
        captureId: id,
        vehicleId: 'ktm_something_else',
        resolvedAt: DateTime(2026, 9, 6),
      ),
      throwsStateError,
    );
    expect((await repository.find(id))!.vehicleId, 'ktm_adventure_390');
  });

  test('markResolved refuses a missing capture', () async {
    await expectLater(
      repository.markResolved(
        captureId: 404,
        vehicleId: 'ktm_adventure_390',
        resolvedAt: DateTime(2026, 9, 5),
      ),
      throwsStateError,
    );
  });

  test('markResolved refuses a blank vehicleId', () async {
    final int id = await createCapture();

    await expectLater(
      repository.markResolved(
        captureId: id,
        vehicleId: '  ',
        resolvedAt: DateTime(2026, 9, 5),
      ),
      throwsArgumentError,
    );
    expect((await repository.find(id))!.status, captureStatusUnresolved);
  });

  test('the database refuses an unresolved capture with a vehicleId', () async {
    await expectLater(
      db.customStatement(
        'INSERT INTO unresolved_bike_captures '
        '(brand, model, variant, selected_year, status, vehicle_id) '
        "VALUES ('KTM', 'Adventure 390', 'Standard', 2024, "
        "'$captureStatusUnresolved', 'ktm_adventure_390')",
      ),
      throwsA(
        isA<Exception>().having(
          (Exception e) => e.toString(),
          'message',
          contains('CHECK constraint failed'),
        ),
      ),
    );
    expect(await repository.all(), isEmpty);
  });

  test('the database refuses a resolved capture with no vehicleId', () async {
    await expectLater(
      db.customStatement(
        'INSERT INTO unresolved_bike_captures '
        '(brand, model, variant, selected_year, status) '
        "VALUES ('KTM', 'Adventure 390', 'Standard', 2024, "
        "'$captureStatusResolved')",
      ),
      throwsA(
        isA<Exception>().having(
          (Exception e) => e.toString(),
          'message',
          contains('CHECK constraint failed'),
        ),
      ),
    );
    expect(await repository.all(), isEmpty);
  });
}
