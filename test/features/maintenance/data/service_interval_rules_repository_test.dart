// T-102 -- the repository reads the local table, not Firestore.
//
// This had no test while it read Firestore, because reading Firestore is not
// testable under `flutter test` without a fake. Reading Drift is, so the move
// is what makes the typed no-rules failure verifiable at all.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/maintenance/data/service_interval_rules_repository.dart';
import 'package:mainstnd/features/maintenance/domain/maintenance_failure.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late ServiceIntervalRulesRepository repo;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mainstnd_rules_repo');
    db = AppDatabase(NativeDatabase(File('${tempDir.path}/reference.sqlite')));
    repo = ServiceIntervalRulesRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('a stored rule parses, and its schedule comes back sorted', () async {
    // Inserted second-service-first on purpose. fromMap sorts ascending so no
    // caller has to, and that guarantee has to survive the change of source.
    await db
        .into(db.serviceIntervalRules)
        .insert(
          ServiceIntervalRulesCompanion.insert(
            vehicleId: 'ktm_390_duke_399',
            costTier: 'premium',
            serviceSchedule: const <dynamic>[
              <String, dynamic>{
                'serviceNumber': 2,
                'serviceLabel': '2nd Free Service',
                'intervalKm': 5000,
                'maintenanceItems': <dynamic>[],
              },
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
                ],
              },
            ],
            source: const <String, dynamic>{
              'sourceUrl': 'https://www.ktm.com/en-in',
            },
            lastVerified: '2026-08-17',
          ),
        );

    final rule = await repo.fetch('ktm_390_duke_399');

    expect(rule.vehicleId, 'ktm_390_duke_399');
    expect(rule.costTier, 'premium');
    expect(rule.serviceSchedule.map((e) => e.serviceNumber).toList(), <int>[
      1,
      2,
    ]);
    expect(rule.serviceSchedule.first.intervalDays, 30);
    expect(rule.serviceSchedule.last.intervalDays, null);
    expect(
      rule.serviceSchedule.first.maintenanceItems.single.itemType,
      'engineOil',
    );

    // T-112's first criterion in the only place it can be shown end to end:
    // both values came off the row this test inserted, through the repository's
    // map, and out of fromMap without being dropped on the way.
    expect(rule.source['sourceUrl'], 'https://www.ktm.com/en-in');
    expect(rule.lastVerified, '2026-08-17');
  });

  test('a vehicle with no row fails with the typed no-rules failure', () async {
    // The empty table is also the un-hydrated state, which is why this stays a
    // typed, UI-relevant failure rather than a generic error.
    await expectLater(
      repo.fetch('bajaj_pulsar_150'),
      throwsA(
        isA<MaintenanceFailure>().having(
          (MaintenanceFailure f) => f.code,
          'code',
          'no-service-rules-for-vehicle',
        ),
      ),
    );
  });

  test('a bad cost tier survives the repository as its own type', () async {
    // T-103's second criterion in the only place it can be shown end to end.
    // `catch (e) => MaintenanceFailure.unknown(e)` sits one line below the
    // `on MaintenanceFailure { rethrow; }`, so nothing but a real subtype
    // relationship keeps this failure from being flattened on the way out.
    //
    // The row inserts because T-101 deliberately left `cost_tier` without a
    // CHECK constraint, for exactly this test.
    await db
        .into(db.serviceIntervalRules)
        .insert(
          ServiceIntervalRulesCompanion.insert(
            vehicleId: 'ktm_390_duke_399',
            costTier: 'medium',
            serviceSchedule: const <dynamic>[],
            source: const <String, dynamic>{
              'sourceUrl': 'https://www.ktm.com/en-in',
            },
            lastVerified: '2026-08-17',
          ),
        );

    Object? thrown;
    try {
      await repo.fetch('ktm_390_duke_399');
    } catch (error) {
      thrown = error;
    }

    expect(thrown, isA<MalformedReferenceDataFailure>());
    final failure = thrown as MalformedReferenceDataFailure;
    expect(failure.field, 'costTier');
    expect(failure.vehicleId, 'ktm_390_duke_399');
    expect(failure.offendingValue, 'medium');

    // Not flattened — `unknown` is what an untyped throw would have become.
    expect(failure.code, isNot('unknown'));
  });
}
