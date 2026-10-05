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
import 'package:uuid/uuid.dart';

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

    expect(db.schemaVersion, 16);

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
      await v1.customStatement('DROP TABLE fill_ups');
      await v1.customStatement('DROP TABLE sync_queue_entries');
      await v1.customStatement('DROP TABLE sync_watermarks');
      await v1.customStatement('DROP TABLE sync_conflicts');
    await v1.customStatement('PRAGMA user_version = 1');
    await v1.close();

    // Reopening runs onUpgrade: the file says 1, the code says 7.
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
    expect(version.read<int>('user_version'), 16);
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
      await v1.customStatement('DROP TABLE fill_ups');
      await v1.customStatement('DROP TABLE sync_queue_entries');
      await v1.customStatement('DROP TABLE sync_watermarks');
      await v1.customStatement('DROP TABLE sync_conflicts');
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

  // ---------------------------------------------------------------------------
  // T-201 Slice 1 — FillUps table and SyncQueueEntries table
  // ---------------------------------------------------------------------------

  group('T-201 Slice 1 — FillUps and SyncQueueEntries schema', () {
    test('schema version is 16 after a fresh open', () async {
      final AppDatabase db = openDatabase();
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();
      expect(db.schemaVersion, 16);
    });

    test(
      'a fresh database creates fill_ups and sync_queue_entries tables',
      () async {
        final AppDatabase db = openDatabase();
        addTearDown(db.close);
        await db.customSelect('SELECT 1').get();
        final rows = await db
            .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
            .get();
        final tables = rows.map((r) => r.read<String>('name')).toList();
        expect(tables, containsAll(<String>['fill_ups', 'sync_queue_entries']));
      },
    );

    test(
      'FillUp row can be inserted and read back with exact field values',
      () async {
        final AppDatabase db = openDatabase();
        addTearDown(db.close);

        const uuid = Uuid();
        final fillUpId = uuid.v4();
        final now = DateTime.now();

        await db
            .into(db.fillUps)
            .insert(
              FillUpsCompanion.insert(
                id: fillUpId,
                timestamp: now,
                litres: 5.5,
                odometerKm: 1050,
                isFullTank: const Value(true),
                costInr: const Value(600.0),
                updatedAt: now,
              ),
            );

        final row = await (db.select(
          db.fillUps,
        )..where((t) => t.id.equals(fillUpId))).getSingle();

        expect(row.id, fillUpId);
        expect(row.litres, 5.5);
        expect(row.odometerKm, 1050);
        expect(row.isFullTank, isTrue);
        expect(row.costInr, 600.0);
        expect(row.pendingSync, isTrue);
        expect(row.retryCount, 0);
      },
    );

    test('UUID is persisted unchanged across a close/reopen cycle', () async {
      final fillUpId = const Uuid().v4();
      final now = DateTime.now();

      final AppDatabase first = openDatabase();
      await first
          .into(first.fillUps)
          .insert(
            FillUpsCompanion.insert(
              id: fillUpId,
              timestamp: now,
              litres: 10.0,
              odometerKm: 2000,
              updatedAt: now,
            ),
          );
      await first.close();

      final AppDatabase second = openDatabase();
      addTearDown(second.close);

      final row = await (second.select(
        second.fillUps,
      )..where((t) => t.id.equals(fillUpId))).getSingle();
      expect(row.id, fillUpId);
    });

    test(
      'litres column is stored and retrieved using the exact field name',
      () async {
        final AppDatabase db = openDatabase();
        addTearDown(db.close);
        await db.customSelect('SELECT 1').get();

        final cols = await db.customSelect('PRAGMA table_info(fill_ups)').get();
        final colNames = cols.map((r) => r.read<String>('name')).toList();
        expect(colNames, contains('litres'));
        expect(colNames, isNot(contains('liters')));
      },
    );

    test('FillUps table has no owner_uid or user_id column (D3a)', () async {
      final AppDatabase db = openDatabase();
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();

      final cols = await db.customSelect('PRAGMA table_info(fill_ups)').get();
      final colNames = cols.map((r) => r.read<String>('name')).toList();
      expect(colNames, isNot(contains('owner_uid')));
      expect(colNames, isNot(contains('user_id')));
    });

    test(
      'FillUps table has no payload column (entity reconstruction, not snapshots)',
      () async {
        final AppDatabase db = openDatabase();
        addTearDown(db.close);
        await db.customSelect('SELECT 1').get();

        final cols = await db.customSelect('PRAGMA table_info(fill_ups)').get();
        final colNames = cols.map((r) => r.read<String>('name')).toList();
        expect(colNames, isNot(contains('payload')));
      },
    );

    test('SyncQueueEntries requires ownerUid (NOT NULL)', () async {
      final AppDatabase db = openDatabase();
      addTearDown(db.close);

      await expectLater(
        db.customStatement(
          'INSERT INTO sync_queue_entries '
          '(entity_type, entity_id, parent_path, operation, sync_status, created_at) '
          "VALUES ('fill_up', 'some-id', 'users/x/bikes/y', 'create', 'pending', 0)",
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('NOT NULL constraint failed'),
          ),
        ),
      );
    });

    test(
      'queue entityId can reference a FillUp UUID and ownerUid is persisted',
      () async {
        final AppDatabase db = openDatabase();
        addTearDown(db.close);

        const fillUpId = 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee';
        const ownerUid = 'test-rider-uid-123';
        final now = DateTime.now();

        await db
            .into(db.fillUps)
            .insert(
              FillUpsCompanion.insert(
                id: fillUpId,
                timestamp: now,
                litres: 5.0,
                odometerKm: 500,
                updatedAt: now,
              ),
            );

        await db
            .into(db.syncQueueEntries)
            .insert(
              SyncQueueEntriesCompanion.insert(
                ownerUid: ownerUid,
                entityType: 'fill_up',
                entityId: fillUpId,
                parentPath: 'users/$ownerUid/bikes/bike-abc',
                operation: 'create',
                syncStatus: 'pending',
                createdAt: now,
              ),
            );

        final entry = await db.select(db.syncQueueEntries).getSingle();
        expect(entry.ownerUid, ownerUid);
        expect(entry.entityId, fillUpId);
        expect(entry.syncStatus, 'pending');
        expect(entry.retryCount, 0);
        expect(entry.errorReason, isNull);
        expect(entry.lastAttemptedAt, isNull);
      },
    );

    test(
      'sync_queue_entries has no payload column (D1: entity reconstruction)',
      () async {
        final AppDatabase db = openDatabase();
        addTearDown(db.close);
        await db.customSelect('SELECT 1').get();

        final cols = await db
            .customSelect('PRAGMA table_info(sync_queue_entries)')
            .get();
        final colNames = cols.map((r) => r.read<String>('name')).toList();
        expect(colNames, isNot(contains('payload')));
      },
    );

    test(
      'v2 → v3 migration adds new tables and preserves existing v2 data',
      () async {
        final AppDatabase v2 = openDatabase();
        await v2
            .into(v2.vehicles)
            .insert(
              VehiclesCompanion.insert(
                vehicleId: 'bajaj_pulsar_ns200',
                brand: 'Bajaj',
                model: 'Pulsar NS200',
                category: 'motorcycle',
                engineDisplacement: 199.5,
                fuelType: 'petrol',
                emissionStandard: 'BS6_PHASE_2',
                buildType: 'local',
                generation: 'Gen2',
                productionFrom: 2020,
                market: 'India',
                status: 'current',
                verificationStatus: 'verified',
                source: const <String, dynamic>{'sourceType': 'owner_manual'},
                lastVerified: '2026-09-01',
              ),
            );
        await v2.customStatement('DROP TABLE fill_ups');
        await v2.customStatement('DROP TABLE sync_queue_entries');
        await v2.customStatement('DROP TABLE sync_watermarks');
        await v2.customStatement('DROP TABLE sync_conflicts');
        await v2.customStatement('PRAGMA user_version = 2');
        await v2.close();

        final AppDatabase upgraded = openDatabase();
        addTearDown(upgraded.close);

        final vehicle = await (upgraded.select(
          upgraded.vehicles,
        )..where((t) => t.vehicleId.equals('bajaj_pulsar_ns200'))).getSingle();
        expect(vehicle.brand, 'Bajaj');

        final fillUps = await upgraded.select(upgraded.fillUps).get();
        expect(fillUps, isEmpty);
        final queue = await upgraded.select(upgraded.syncQueueEntries).get();
        expect(queue, isEmpty);

        final versionRow = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(versionRow.read<int>('user_version'), 16);
      },
    );

    test('v1 → v3 migration adds all three incremental tables', () async {
      final AppDatabase v1 = openDatabase();
      await v1.customSelect('SELECT 1').get();
      await v1.customStatement('DROP TABLE fill_ups');
      await v1.customStatement('DROP TABLE sync_queue_entries');
      await v1.customStatement('DROP TABLE unresolved_bike_captures');
      await v1.customStatement('DROP TABLE sync_watermarks');
      await v1.customStatement('DROP TABLE sync_conflicts');
      await v1.customStatement('PRAGMA user_version = 1');
      await v1.close();

      final AppDatabase upgraded = openDatabase();
      addTearDown(upgraded.close);

      final rows = await upgraded
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final tables = rows.map((r) => r.read<String>('name')).toList();
      expect(
        tables,
        containsAll(<String>[
          'unresolved_bike_captures',
          'fill_ups',
          'sync_queue_entries',
        ]),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // T-203 — sync_queue_entries.failure_code (schema v6)
  // ---------------------------------------------------------------------------

  group('T-203 — failure_code column migration', () {
    test(
      'v5 → v7 adds failure_code and preserves existing queue rows',
      () async {
        // A genuine v5 file, built the drift-safe way: open the current schema
        // and take away the things v6 and v7 add. DROP COLUMN needs
        // SQLite >= 3.35.
        final AppDatabase v5 = openDatabase();
        await v5
            .into(v5.syncQueueEntries)
            .insert(
              SyncQueueEntriesCompanion.insert(
                ownerUid: 'uid-1',
                entityType: 'fill_up',
                entityId: 'entity-1',
                parentPath: 'users/uid-1/bikes/bike-1',
                operation: 'create',
                syncStatus: 'pending',
                createdAt: DateTime(2026, 9, 9),
              ),
            );
        await v5.customStatement(
          'ALTER TABLE sync_queue_entries DROP COLUMN failure_code',
        );
        await v5.customStatement('ALTER TABLE fill_ups DROP COLUMN bike_id');
        await v5.customStatement(
          'ALTER TABLE fill_ups DROP COLUMN authoritative_updated_at',
        );
        await v5.customStatement(
          'ALTER TABLE rider_metrics DROP COLUMN services_logged',
        );
        await v5.customStatement(
          'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
        );
        // v9 pull tables must also be absent for a genuine v5 file.
        await v5.customStatement('DROP TABLE sync_watermarks');
        await v5.customStatement('DROP TABLE sync_conflicts');
        await v5.customStatement('PRAGMA user_version = 5');
        await v5.close();

        // Reopening runs onUpgrade: the file says 5, the code says 7.
        final AppDatabase upgraded = openDatabase();
        addTearDown(upgraded.close);

        final cols = await upgraded
            .customSelect('PRAGMA table_info(sync_queue_entries)')
            .get();
        final colNames = cols.map((r) => r.read<String>('name')).toList();
        expect(colNames, contains('failure_code'));

        // The pre-existing row survived; its new column defaults to null.
        final entry = await upgraded
            .select(upgraded.syncQueueEntries)
            .getSingle();
        expect(entry.entityId, 'entity-1');
        expect(entry.syncStatus, 'pending');
        expect(entry.failureCode, isNull);

        // The v7 step ran in the same upgrade.
        final fillUpCols = await upgraded
            .customSelect('PRAGMA table_info(fill_ups)')
            .get();
        expect(
          fillUpCols.map((r) => r.read<String>('name')).toList(),
          contains('bike_id'),
        );

        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 16);
      },
    );

    test(
      'v3 → v7 runs every intermediate step without duplicate-column errors',
      () async {
        // The regression guard for the T-202 duplicate-column lesson: a device
        // stuck at v3 must gain rider_metrics (v4), odometer_was_reset (v5),
        // failure_code (v6) and bike_id (v7) in one upgrade, and the `from >= 3`
        // guards must stop the v1/v2 createTable path from also re-adding the
        // columns.
        final AppDatabase v3 = openDatabase();
        await v3.customSelect('SELECT 1').get();
        await v3.customStatement('DROP TABLE rider_metrics'); // added at v4
        await v3.customStatement(
          'ALTER TABLE fill_ups DROP COLUMN odometer_was_reset', // added at v5
        );
        await v3.customStatement(
          'ALTER TABLE sync_queue_entries DROP COLUMN failure_code', // added at v6
        );
        await v3.customStatement(
          'ALTER TABLE fill_ups DROP COLUMN bike_id', // added at v7
        );
        await v3.customStatement(
          'ALTER TABLE fill_ups DROP COLUMN authoritative_updated_at', // v8
        );
        // v9 pull tables must also be absent for a genuine v3 file.
        await v3.customStatement('DROP TABLE sync_watermarks');
        await v3.customStatement('DROP TABLE sync_conflicts');
        await v3.customStatement('PRAGMA user_version = 3');
        await v3.close();

        final AppDatabase upgraded = openDatabase();
        addTearDown(upgraded.close);
        // Triggers the migration; must not throw "duplicate column name".
        await upgraded.customSelect('SELECT 1').get();

        final tables =
            (await upgraded
                    .customSelect(
                      "SELECT name FROM sqlite_master WHERE type = 'table'",
                    )
                    .get())
                .map((r) => r.read<String>('name'))
                .toList();
        expect(tables, contains('rider_metrics'));

        final fillUpCols =
            (await upgraded.customSelect('PRAGMA table_info(fill_ups)').get())
                .map((r) => r.read<String>('name'))
                .toList();
        expect(fillUpCols, contains('odometer_was_reset'));

        final queueCols =
            (await upgraded
                    .customSelect('PRAGMA table_info(sync_queue_entries)')
                    .get())
                .map((r) => r.read<String>('name'))
                .toList();
        expect(queueCols, contains('failure_code'));
        expect(fillUpCols, contains('bike_id'));

        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 16);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // T-207 — the fill-up counter is local-first, so it must survive a restart
  // ---------------------------------------------------------------------------

  test('the fill-up counter survives a close/reopen cycle', () async {
    // Same restart technique as the rows test above: write, close, then open a
    // second AppDatabase over the same file. Nothing is carried in memory, so
    // what comes back is what SQLite actually persisted.
    final AppDatabase first = openDatabase();
    await first
        .into(first.riderMetrics)
        .insert(
          RiderMetricsCompanion.insert(
            ownerUid: 'uid-1',
            fillUpsLogged: const Value(3),
            updatedAt: DateTime(2026, 9, 12, 9),
          ),
        );
    await first.close();

    final AppDatabase second = openDatabase();
    addTearDown(second.close);

    final row = await (second.select(
      second.riderMetrics,
    )..where((t) => t.ownerUid.equals('uid-1'))).getSingle();
    expect(row.ownerUid, 'uid-1');
    expect(row.fillUpsLogged, 3);
  });

  // ---------------------------------------------------------------------------
  // T-301 Slice 2 — fill_ups.authoritative_updated_at migration (D301-1)
  // ---------------------------------------------------------------------------

  group('T-301 Slice 2 — authoritative_updated_at column migration', () {
    test(
      'v7 → v8 adds the column, nulls existing rows, preserves queue',
      () async {
        // A genuine v7 file: open the current schema and take away the one
        // thing v8 adds. DROP COLUMN needs SQLite >= 3.35.
        final AppDatabase v7 = openDatabase();
        await v7
            .into(v7.fillUps)
            .insert(
              FillUpsCompanion.insert(
                id: 'fillup-1',
                timestamp: DateTime(2026, 9, 1, 10),
                litres: 10.5,
                odometerKm: 5000,
                updatedAt: DateTime(2026, 9, 1, 10),
              ),
            );
        await v7
            .into(v7.syncQueueEntries)
            .insert(
              SyncQueueEntriesCompanion.insert(
                ownerUid: 'uid-1',
                entityType: 'fill_up',
                entityId: 'fillup-1',
                parentPath: 'users/uid-1/bikes/bike-1',
                operation: 'create',
                syncStatus: 'pending',
                createdAt: DateTime(2026, 9, 1, 10),
              ),
            );
        await v7.customStatement(
          'ALTER TABLE fill_ups DROP COLUMN authoritative_updated_at',
        );
        await v7.customStatement(
          'ALTER TABLE rider_metrics DROP COLUMN services_logged',
        );
        await v7.customStatement(
          'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
        );
        // v9 pull tables must also be absent for a genuine v7 file.
        await v7.customStatement('DROP TABLE sync_watermarks');
        await v7.customStatement('DROP TABLE sync_conflicts');
        await v7.customStatement('PRAGMA user_version = 7');
        await v7.close();

        // Reopening runs onUpgrade: the file says 7, the code says 8.
        final AppDatabase upgraded = openDatabase();
        addTearDown(upgraded.close);

        final cols = await upgraded
            .customSelect('PRAGMA table_info(fill_ups)')
            .get();
        expect(
          cols.map((r) => r.read<String>('name')).toList(),
          contains('authoritative_updated_at'),
        );

        // The pre-existing row survived with no authoritative time: null
        // means "never backend-written", never a fabricated timestamp.
        final row = await upgraded.select(upgraded.fillUps).getSingle();
        expect(row.id, 'fillup-1');
        expect(row.authoritativeUpdatedAt, isNull);
        expect(row.updatedAt, DateTime(2026, 9, 1, 10));

        // The pending queue row survived untouched.
        final entry = await upgraded
            .select(upgraded.syncQueueEntries)
            .getSingle();
        expect(entry.entityId, 'fillup-1');
        expect(entry.syncStatus, 'pending');

        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 16);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // T-304 Slice 1 — fill_ups.bike_id column migration (T-304 D1)
  // ---------------------------------------------------------------------------

  group('T-304 Slice 1 — bike_id column migration', () {
    test(
      'v6 → v7 adds bike_id and preserves existing rows as unattributed',
      () async {
        // A genuine v6 file, built the drift-safe way: open the current schema
        // and take away the one thing v7 adds. DROP COLUMN needs SQLite >= 3.35.
        final AppDatabase v6 = openDatabase();
        await v6
            .into(v6.fillUps)
            .insert(
              FillUpsCompanion.insert(
                id: 'fillup-1',
                timestamp: DateTime(2026, 9, 1, 10),
                litres: 10.5,
                odometerKm: 5000,
                updatedAt: DateTime(2026, 9, 1, 10),
              ),
            );
        await v6.customStatement('ALTER TABLE fill_ups DROP COLUMN bike_id');
        await v6.customStatement(
          'ALTER TABLE fill_ups DROP COLUMN authoritative_updated_at',
        );
        await v6.customStatement(
          'ALTER TABLE rider_metrics DROP COLUMN services_logged',
        );
        await v6.customStatement(
          'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
        );
        // v9 pull tables must also be absent for a genuine v6 file.
        await v6.customStatement('DROP TABLE sync_watermarks');
        await v6.customStatement('DROP TABLE sync_conflicts');
        await v6.customStatement('PRAGMA user_version = 6');
        await v6.close();

        // Reopening runs onUpgrade: the file says 6, the code says 7.
        final AppDatabase upgraded = openDatabase();
        addTearDown(upgraded.close);

        final cols = await upgraded
            .customSelect('PRAGMA table_info(fill_ups)')
            .get();
        final colNames = cols.map((r) => r.read<String>('name')).toList();
        expect(colNames, contains('bike_id'));

        // The pre-existing row survived; T-304 D1: its new column reads NULL,
        // which means unattributed — never fabricated, never defaulted.
        final row = await upgraded.select(upgraded.fillUps).getSingle();
        expect(row.id, 'fillup-1');
        expect(row.litres, 10.5);
        expect(row.bikeId, isNull);

        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 16);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // T-301 Slice 3 — v9 pull tables (sync_watermarks, sync_conflicts)
  // ---------------------------------------------------------------------------

  group('T-301 Slice 3 — v9 pull tables', () {
    test('v8 → v9 creates both tables and preserves existing rows', () async {
      // A genuine v8 file: open the current schema and take away the two
      // tables v9 adds.
      final AppDatabase v8 = openDatabase();
      await v8.into(v8.fillUps).insert(
            FillUpsCompanion.insert(
              id: 'fillup-1',
              timestamp: DateTime(2026, 9, 1, 10),
              litres: 10.5,
              odometerKm: 5000,
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );
      await v8.customStatement('DROP TABLE sync_watermarks');
      await v8.customStatement('DROP TABLE sync_conflicts');
      await v8.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN services_logged',
      );
      await v8.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
      );
      await v8.customStatement('PRAGMA user_version = 8');
      await v8.close();

      // Reopening runs onUpgrade: the file says 8, the code says 9.
      final AppDatabase upgraded = openDatabase();
      addTearDown(upgraded.close);
      await upgraded.customSelect('SELECT 1').get();

      final tables = (await upgraded
              .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'")
              .get())
          .map((r) => r.read<String>('name'))
          .toList();
      expect(tables, containsAll(['sync_watermarks', 'sync_conflicts']));

      // Pre-existing rows survived.
      expect(await upgraded.select(upgraded.fillUps).get(), hasLength(1));

      // New tables are writable with the v9 schema.
      await upgraded.into(upgraded.syncWatermarks).insert(
            SyncWatermarksCompanion.insert(
              scope: 'fillUps/uid-1/bike-1',
              ownerUid: 'uid-1',
              bikeId: 'bike-1',
              updatedAt: DateTime(2026, 9, 17),
            ),
          );
      expect(await upgraded.select(upgraded.syncWatermarks).get(),
          hasLength(1));

      final version =
          await upgraded.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 16);
    });
  });

  // v11 drops the removed auth-halt marker table.
  // ---------------------------------------------------------------------------

  group('v11 drops auth_halt_markers', () {
    test('v10 → v11 drops the marker table and preserves existing rows',
        () async {
      // A genuine v10 file: the current schema plus the v10 marker
      // table with one row in it.
      final AppDatabase v10 = openDatabase();
      await v10.into(v10.fillUps).insert(
            FillUpsCompanion.insert(
              id: 'fillup-1',
              timestamp: DateTime(2026, 9, 1, 10),
              litres: 10.5,
              odometerKm: 5000,
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );
      await v10.customStatement(
        'CREATE TABLE auth_halt_markers (owner_uid TEXT NOT NULL, '
        'halted_at INTEGER NOT NULL, arming_source TEXT NOT NULL, '
        'PRIMARY KEY (owner_uid))',
      );
      await v10.customStatement(
        "INSERT INTO auth_halt_markers (owner_uid, halted_at, "
        "arming_source) VALUES ('uid-1', 0, 'second401')",
      );
      await v10.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN services_logged',
      );
      await v10.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
      );
      await v10.customStatement('PRAGMA user_version = 10');
      await v10.close();

      // Reopening runs onUpgrade: the file says 10, the code says 16.
      final AppDatabase upgraded = openDatabase();
      addTearDown(upgraded.close);
      await upgraded.customSelect('SELECT 1').get();

      final tables = (await upgraded
              .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'")
              .get())
          .map((r) => r.read<String>('name'))
          .toList();
      expect(tables, isNot(contains('auth_halt_markers')));

      // Pre-existing rows survived.
      expect(await upgraded.select(upgraded.fillUps).get(), hasLength(1));

      final version =
          await upgraded.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 16);
    });
  });

  // v12 adds service_records + rider_metrics.services_logged (T-305).
  // ---------------------------------------------------------------------------

  group('v12 service records', () {
    test('fresh open creates the table with version 12', () async {
      final AppDatabase db = openDatabase();
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();

      final tables = (await db
              .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'")
              .get())
          .map((r) => r.read<String>('name'))
          .toList();
      expect(tables, contains('service_records'));
      expect(db.schemaVersion, 16);
    });

    test('v11 → v12 creates the table, adds the counter, keeps rows',
        () async {
      // A genuine v11 file: current tables minus the v12 additions.
      final AppDatabase v11 = openDatabase();
      await v11.into(v11.fillUps).insert(
            FillUpsCompanion.insert(
              id: 'fillup-1',
              timestamp: DateTime(2026, 9, 1, 10),
              litres: 10.5,
              odometerKm: 5000,
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );
      await v11.into(v11.riderMetrics).insert(
            RiderMetricsCompanion.insert(
              ownerUid: 'uid-1',
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );
      await v11.customStatement('DROP TABLE service_records');
      await v11.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN services_logged',
      );
      await v11.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
      );
      await v11.customStatement('PRAGMA user_version = 11');
      await v11.close();

      // Reopening runs onUpgrade: the file says 11, the code says 16.
      final AppDatabase upgraded = openDatabase();
      addTearDown(upgraded.close);
      await upgraded.customSelect('SELECT 1').get();

      // Table created, counter backfilled to 0, old rows intact.
      await upgraded.into(upgraded.serviceRecords).insert(
            ServiceRecordsCompanion.insert(
              id: 'svc-1',
              bikeId: 'bike-1',
              serviceType: 'Oil change',
              odometerKm: 5000,
              serviceDate: DateTime(2026, 9, 20, 10),
              updatedAt: DateTime(2026, 9, 20, 10),
            ),
          );
      expect(await upgraded.select(upgraded.serviceRecords).get(),
          hasLength(1));
      expect(
        (await upgraded.select(upgraded.riderMetrics).getSingle())
            .servicesLogged,
        0,
      );
      expect(await upgraded.select(upgraded.fillUps).get(), hasLength(1));

      final version =
          await upgraded.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 16);
    });
  });

  // v13 adds rider_documents (T-311).
  // ---------------------------------------------------------------------------

  group('v13 rider documents', () {
    test('fresh open creates the table with version 16', () async {
      final AppDatabase db = openDatabase();
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();

      final tables = (await db
              .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'")
              .get())
          .map((r) => r.read<String>('name'))
          .toList();
      expect(tables, contains('rider_documents'));
      expect(db.schemaVersion, 16);
    });

    test('v12 → v13 creates the table and keeps rows', () async {
      // A genuine v12 file: current schema minus the v13 table.
      final AppDatabase v12 = openDatabase();
      await v12.into(v12.fillUps).insert(
            FillUpsCompanion.insert(
              id: 'fillup-1',
              timestamp: DateTime(2026, 9, 1, 10),
              litres: 10.5,
              odometerKm: 5000,
              updatedAt: DateTime(2026, 9, 1, 10),
            ),
          );
      await v12.customStatement('DROP TABLE rider_documents');
      await v12.customStatement(
        'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
      );
      await v12.customStatement('PRAGMA user_version = 12');
      await v12.close();

      // Reopening runs onUpgrade: the file says 12, the code says 16.
      final AppDatabase upgraded = openDatabase();
      addTearDown(upgraded.close);
      await upgraded.customSelect('SELECT 1').get();

      await upgraded.into(upgraded.riderDocuments).insert(
            RiderDocumentsCompanion.insert(
              id: 'doc-1',
              bikeId: 'bike-1',
              docType: 'puc',
              docNumber: 'PUC 123',
              issueDate: DateTime(2026, 1, 10),
              expiryDate: DateTime(2026, 7, 10),
              updatedAt: DateTime(2026, 1, 10),
            ),
          );
      expect(await upgraded.select(upgraded.riderDocuments).get(),
          hasLength(1));
      expect(await upgraded.select(upgraded.fillUps).get(), hasLength(1));

      final version =
          await upgraded.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 16);
    });
  });
}
