// T-101 acceptance tests.
//
// These use AppDatabase's executor-taking constructor with a real file in a
// temp directory -- not AppDatabase.forApp(), which reaches for
// path_provider and has no plugin to answer it under `flutter test`.
//
// The seeded values are copied verbatim from firestore-seed/seed-data/, so
// the round-trip test also checks the schema accepts the real dataset rather
// than only values invented to fit it.
//
// The last two tests belong to T-104: they are the v1-to-v2 migration, the
// only tests here that need a file both written and reopened at two different
// schema versions.

import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';

void main() {
  late Directory tempDir;
  late File dbFile;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mainstnd_reference_db');
    dbFile = File('${tempDir.path}/reference.sqlite');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  AppDatabase openDatabase() => AppDatabase(NativeDatabase(dbFile));

  test('a fresh database creates all four tables', () async {
    final AppDatabase db = openDatabase();
    addTearDown(db.close);

    // Drift opens lazily, so the migration runs on the first query rather
    // than on construction. This is what triggers it.
    await db.customSelect('SELECT 1').get();

    expect(db.schemaVersion, 2);

    final List<QueryRow> rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    final List<String> tables = rows
        .map((QueryRow row) => row.read<String>('name'))
        .toList();

    expect(
      tables,
      containsAll(<String>[
        'vehicles',
        'service_interval_rules',
        'warranty_rules',
        'unresolved_bike_captures',
      ]),
    );
  });

  test(
    'a service-interval row with no cost tier is refused by the database',
    () async {
      final AppDatabase db = openDatabase();
      addTearDown(db.close);

      // Raw SQL deliberately. ServiceIntervalRulesCompanion.insert marks
      // costTier `required`, so Dart already makes omitting it a compile
      // error -- which is exactly why proving the column constraint needs a
      // path that goes around the generated code.
      await expectLater(
        db.customStatement(
          'INSERT INTO service_interval_rules '
          '(vehicle_id, service_schedule, source, last_verified) '
          "VALUES ('ktm_390_duke_399', '[]', '{}', '2026-08-17')",
        ),
        throwsA(
          isA<Exception>().having(
            (Exception e) => e.toString(),
            'message',
            contains('NOT NULL constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.serviceIntervalRules).get(), isEmpty);
    },
  );

  test('rows survive being written, closed and reopened', () async {
    // Values are the real KTM row from firestore-seed/seed-data/, trimmed to
    // one service entry. Note sourcePage (a number) here against sourcePages
    // (an array) on the other two tables -- the asymmetry that made these
    // JSON columns rather than one shared table.
    const Map<String, dynamic> vehicleSource = <String, dynamic>{
      'sourceUrl': 'https://www.ktm.com/en-in',
      'sourceTitle': "KTM 390 Duke Owner's Manual",
      'sourceType': 'owner_manual',
      'sourceVersion': '2026 Edition',
      'sourceDate': '2026-04-20',
      'sourcePage': 42,
    };

    final AppDatabase first = openDatabase();
    await first
        .into(first.vehicles)
        .insert(
          VehiclesCompanion.insert(
            vehicleId: 'ktm_390_duke_399',
            brand: 'KTM',
            model: '390 Duke',
            variant: const Value('Standard'),
            category: 'motorcycle',
            engineDisplacement: 398.63,
            fuelType: 'petrol',
            emissionStandard: 'BS6_PHASE_2',
            buildType: 'CKD',
            buildTypeSourceText: const Value('Assembled in India'),
            generation: '399cc Generation',
            productionFrom: 2024,
            market: 'India',
            status: 'current',
            verificationStatus: 'needs_review',
            source: vehicleSource,
            lastVerified: '2026-08-16',
          ),
        );
    // productionTo and manufacturerModelCode are left out on purpose: both
    // are null in the seeded row, so omitting them exercises the nullable
    // columns rather than only the populated ones.
    await first
        .into(first.serviceIntervalRules)
        .insert(
          ServiceIntervalRulesCompanion.insert(
            vehicleId: 'ktm_390_duke_399',
            costTier: 'premium',
            serviceSchedule: const <dynamic>[
              <String, dynamic>{
                'serviceNumber': 1,
                'serviceLabel': '1st Free Service',
                'intervalKm': 500,
                'intervalDays': 30,
                'maintenanceItems': <dynamic>[
                  <String, dynamic>{
                    'item': 'Engine oil',
                    'action': 'replace',
                    'itemType': 'engineOil',
                    'priority': 'required',
                    'notes': null,
                  },
                  <String, dynamic>{
                    'item': 'Air filter',
                    'action': 'inspect',
                    'itemType': null,
                    'priority': 'recommended',
                    'notes': null,
                  },
                ],
              },
            ],
            source: const <String, dynamic>{
              'sourceUrl': 'https://www.ktm.com/en-in',
              'sourceTitle': "KTM 390 Duke Owner's Manual",
              'sourceType': 'owner_manual',
              'sourceVersion': '2026 Edition',
              'sourceDate': '2026-04-20',
              'sourcePages': <String>['40-45'],
            },
            lastVerified: '2026-08-17',
          ),
        );
    await first
        .into(first.warrantyRules)
        .insert(
          WarrantyRulesCompanion.insert(
            brandId: 'ktm',
            brand: 'KTM',
            warrantyPeriodMonths: const Value(24),
            paidServiceWindowDays: const Value(90),
            disclaimerNote:
                'Verify current terms with your KTM dealer or the '
                'official warranty booklet before making service decisions '
                'based on this data.',
            conditions: const <dynamic>[
              <String, dynamic>{
                'type': 'modification',
                'description':
                    'Non-OEM exhaust or ECU modifications void '
                    'engine and emissions warranty.',
                'severity': 'warranty_relevant',
              },
            ],
            source: const <String, dynamic>{
              'sourceUrl': 'https://www.ktm.com/en-in',
              'sourceTitle': 'KTM India Warranty Policy',
              'sourceType': 'warranty_booklet',
              'sourceVersion': '2026 Edition',
              'sourceDate': '2026-04-20',
              'sourcePages': <String>['3-5'],
            },
            lastVerified: '2026-08-16',
          ),
        );
    await first.close();

    // A second AppDatabase over the same file: new instance, new connection,
    // nothing carried across in memory. This is the restart.
    final AppDatabase second = openDatabase();
    addTearDown(second.close);

    final vehicle = await (second.select(
      second.vehicles,
    )..where((t) => t.vehicleId.equals('ktm_390_duke_399'))).getSingle();
    expect(vehicle.engineDisplacement, 398.63);
    expect(vehicle.variant, 'Standard');
    expect(vehicle.productionTo, isNull);
    expect(vehicle.manufacturerModelCode, isNull);
    expect(vehicle.source['sourcePage'], 42);

    final rule = await (second.select(
      second.serviceIntervalRules,
    )..where((t) => t.vehicleId.equals('ktm_390_duke_399'))).getSingle();
    expect(rule.costTier, 'premium');
    final service = rule.serviceSchedule.single as Map<String, dynamic>;
    expect(service['serviceLabel'], '1st Free Service');
    final items = service['maintenanceItems'] as List<dynamic>;
    expect((items.first as Map<String, dynamic>)['itemType'], 'engineOil');
    expect((items.last as Map<String, dynamic>)['itemType'], isNull);
    expect((rule.source['sourcePages'] as List<dynamic>).single, '40-45');

    // brandId 'ktm' against brand 'KTM' is the one place the schema keeps a
    // field that duplicates the document id, because the id is a slug and the
    // field is the display form.
    final warranty = await (second.select(
      second.warrantyRules,
    )..where((t) => t.brandId.equals('ktm'))).getSingle();
    expect(warranty.brand, 'KTM');
    expect(warranty.warrantyPeriodMonths, 24);
    expect(warranty.warrantyPeriodKm, isNull);
    expect(warranty.paidServiceWindowDays, 90);
  });

  test('the v2 migration adds the capture table and keeps the data', () async {
    // T-104 Section 14. A v1 file, built the one way that cannot drift out of
    // step with the generated schema: open the current one and take away the
    // only thing v2 added. v1 is exactly v2 without this table.
    final AppDatabase v1 = openDatabase();
    await v1
        .into(v1.vehicles)
        .insert(
          VehiclesCompanion.insert(
            vehicleId: 'ktm_390_duke_399',
            brand: 'KTM',
            model: '390 Duke',
            variant: const Value('Standard'),
            category: 'motorcycle',
            engineDisplacement: 398.63,
            fuelType: 'petrol',
            emissionStandard: 'BS6_PHASE_2',
            buildType: 'CKD',
            generation: '399cc Generation',
            productionFrom: 2024,
            market: 'India',
            status: 'current',
            verificationStatus: 'needs_review',
            source: const <String, dynamic>{'sourceType': 'owner_manual'},
            lastVerified: '2026-08-16',
          ),
        );
    await v1.customStatement('DROP TABLE unresolved_bike_captures');
    await v1.customStatement('PRAGMA user_version = 1');
    await v1.close();

    // Reopening runs onUpgrade: the file says 1, the code says 2.
    final AppDatabase upgraded = openDatabase();
    addTearDown(upgraded.close);

    final vehicle = await (upgraded.select(
      upgraded.vehicles,
    )..where((t) => t.vehicleId.equals('ktm_390_duke_399'))).getSingle();
    expect(vehicle.brand, 'KTM');
    expect(vehicle.model, '390 Duke');
    expect(vehicle.variant, 'Standard');
    expect(vehicle.engineDisplacement, 398.63);
    expect(vehicle.productionFrom, 2024);
    expect(vehicle.source['sourceType'], 'owner_manual');

    // The table the migration was for, present and empty.
    final captures = await upgraded
        .select(upgraded.unresolvedBikeCaptures)
        .get();
    expect(captures, isEmpty);

    final QueryRow version = await upgraded
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 2);
  });

  test('the migrated capture table enforces the CHECK constraint', () async {
    // The two raw-SQL CHECK tests in unresolved_capture_repository_test.dart
    // run against a table built by onCreate/createAll. This one proves the same
    // invariant on the table Migrator.createTable builds during the upgrade,
    // which is the only path an already-installed app takes. Same v1 file
    // technique as the test above, without the reference data: what is under
    // test here is the constraint, not the survival of the three other tables.
    final AppDatabase v1 = openDatabase();
    await v1.customSelect('SELECT 1').get();
    await v1.customStatement('DROP TABLE unresolved_bike_captures');
    await v1.customStatement('PRAGMA user_version = 1');
    await v1.close();

    final AppDatabase upgraded = openDatabase();
    addTearDown(upgraded.close);

    // An unresolved capture must not carry a vehicleId.
    await expectLater(
      upgraded.customStatement(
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

    // A resolved capture must carry one.
    await expectLater(
      upgraded.customStatement(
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

    final rows = await upgraded.select(upgraded.unresolvedBikeCaptures).get();
    expect(rows, isEmpty);
  });
}
