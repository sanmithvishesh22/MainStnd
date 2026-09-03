// T-102 acceptance tests -- the hydrate and refresh path.
//
// Rules.md Section 5 requires the fresh-device path get its own test because
// it is the one most likely to be quietly broken. These cover all four of its
// states: empty tables, a second run over populated ones, a whole-number
// engineDisplacement, and no network.
//
// The fetcher is stubbed rather than faked with a package. The stub honours
// `since` the same way the Firestore query does, so what is actually under
// test is the watermark the hydrator computes and hands over, plus the column
// mapping -- and no new dependency lands in pubspec.yaml for it.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/reference_data_hydrator.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mainstnd_hydrate');
    db = AppDatabase(NativeDatabase(File('${tempDir.path}/reference.sqlite')));
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  // Copied from firestore-seed/seed-data/, trimmed. `id` is present exactly
  // as it is in those files: seed.js strips it before writing, and the real
  // fetcher puts the document id back under the same key.
  Map<String, dynamic> vehicle({
    String id = 'ktm_390_duke_399',
    Object displacement = 398.63,
    String lastVerified = '2026-08-16',
  }) => <String, dynamic>{
    'id': id,
    'brand': 'KTM',
    'model': '390 Duke',
    'variant': 'Standard',
    'category': 'motorcycle',
    'engineDisplacement': displacement,
    'fuelType': 'petrol',
    'emissionStandard': 'BS6_PHASE_2',
    'buildType': 'CKD',
    'buildTypeSourceText': 'Assembled in India',
    'generation': '399cc Generation',
    'productionFrom': 2024,
    'productionTo': null,
    'market': 'India',
    'status': 'current',
    'manufacturerModelCode': null,
    'verificationStatus': 'needs_review',
    'source': <String, dynamic>{
      'sourceUrl': 'https://www.ktm.com/en-in',
      'sourcePage': 42,
    },
    'lastVerified': lastVerified,
  };

  final Map<String, dynamic> rule = <String, dynamic>{
    'id': 'ktm_390_duke_399',
    'costTier': 'premium',
    'serviceSchedule': <dynamic>[
      <String, dynamic>{'serviceNumber': 1, 'intervalKm': 500},
    ],
    'source': <String, dynamic>{'sourcePages': <String>['40-45']},
    'lastVerified': '2026-08-17',
  };

  final Map<String, dynamic> warranty = <String, dynamic>{
    'id': 'ktm',
    'brand': 'KTM',
    'warrantyPeriodMonths': 24,
    'warrantyPeriodKm': null,
    'paidServiceWindowDays': 90,
    'disclaimerNote': 'Verify current terms with your KTM dealer.',
    'conditions': <dynamic>[
      <String, dynamic>{'type': 'modification'},
    ],
    'source': <String, dynamic>{'sourcePages': <String>['3-5']},
    'lastVerified': '2026-08-16',
  };

  /// A stub that filters its fixture by `since` exactly as the Firestore
  /// query does, and records every watermark it was handed.
  ReferenceFetcher fetcherFor(
    Map<String, List<Map<String, dynamic>>> fixture,
    Map<String, String?> handed,
  ) {
    return (String collection, String? since) async {
      handed[collection] = since;
      final List<Map<String, dynamic>> docs =
          fixture[collection] ?? const <Map<String, dynamic>>[];
      if (since == null) return docs;
      return docs
          .where(
            (Map<String, dynamic> d) =>
                (d['lastVerified'] as String).compareTo(since) >= 0,
          )
          .toList();
    };
  }

  Map<String, List<Map<String, dynamic>>> fullFixture() =>
      <String, List<Map<String, dynamic>>>{
        'vehicles': <Map<String, dynamic>>[vehicle()],
        'serviceIntervalRules': <Map<String, dynamic>>[rule],
        'warrantyRules': <Map<String, dynamic>>[warranty],
      };

  test('a fresh install populates all three tables', () async {
    final Map<String, String?> handed = <String, String?>{};
    await ReferenceDataHydrator(db, fetcherFor(fullFixture(), handed)).refresh();

    // No watermark existed, so all three queries had to go out unbounded.
    expect(handed, <String, String?>{
      'vehicles': null,
      'serviceIntervalRules': null,
      'warrantyRules': null,
    });

    final VehicleRow row = await db.select(db.vehicles).getSingle();
    expect(row.vehicleId, 'ktm_390_duke_399');
    expect(row.engineDisplacement, 398.63);
    expect(row.productionTo, null);
    expect(row.source['sourcePage'], 42);
    expect(row.lastVerified, '2026-08-16');

    final ServiceIntervalRuleRow ruleRow = await db
        .select(db.serviceIntervalRules)
        .getSingle();
    expect(ruleRow.costTier, 'premium');
    expect(
      (ruleRow.serviceSchedule.single as Map<String, dynamic>)['intervalKm'],
      500,
    );

    final WarrantyRuleRow warrantyRow = await db
        .select(db.warrantyRules)
        .getSingle();
    expect(warrantyRow.brandId, 'ktm');
    expect(warrantyRow.brand, 'KTM');
    expect(warrantyRow.warrantyPeriodKm, null);
  });

  test('a second run sends the watermark and changes nothing', () async {
    final Map<String, String?> handed = <String, String?>{};
    final ReferenceFetcher fetch = fetcherFor(fullFixture(), handed);

    await ReferenceDataHydrator(db, fetch).refresh();
    await ReferenceDataHydrator(db, fetch).refresh();

    // Each collection's own MAX(last_verified), not one shared value: the
    // service rules were verified a day after the vehicle.
    expect(handed, <String, String?>{
      'vehicles': '2026-08-16',
      'serviceIntervalRules': '2026-08-17',
      'warrantyRules': '2026-08-16',
    });

    // `>=` means the second run re-reads that same day's cohort rather than
    // missing a document edited on the day of the last refresh. So the write
    // has to be an idempotent upsert: one row, not two, and not a conflict.
    expect((await db.select(db.vehicles).get()).length, 1);
    expect((await db.select(db.serviceIntervalRules).get()).length, 1);
    expect((await db.select(db.warrantyRules).get()).length, 1);
    expect(
      (await db.select(db.vehicles).getSingle()).engineDisplacement,
      398.63,
    );
  });

  test('a whole-number engineDisplacement hydrates without throwing', () async {
    // Firestore returns 400 as an int, and both seeded displacements are
    // non-whole, so a bare `as double` cast passes today and breaks on the
    // first round-numbered bike in the real dataset.
    final Map<String, List<Map<String, dynamic>>> fixture = fullFixture();
    fixture['vehicles'] = <Map<String, dynamic>>[
      vehicle(displacement: 400),
    ];

    await ReferenceDataHydrator(
      db,
      fetcherFor(fixture, <String, String?>{}),
    ).refresh();

    expect((await db.select(db.vehicles).getSingle()).engineDisplacement, 400.0);
  });

  test('no network leaves the existing cache readable and throws nothing', () async {
    final Map<String, String?> handed = <String, String?>{};
    await ReferenceDataHydrator(db, fetcherFor(fullFixture(), handed)).refresh();

    Future<List<Map<String, dynamic>>> offline(String _, String? _) async {
      throw Exception('network unavailable');
    }

    // T-102's Check: an offline relaunch must degrade to the local cache
    // rather than blocking or failing the read.
    await expectLater(ReferenceDataHydrator(db, offline).refresh(), completes);
    expect((await db.select(db.vehicles).getSingle()).brand, 'KTM');
  });
}
