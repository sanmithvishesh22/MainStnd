// T-102 -- the reference-data cache: hydrate on first launch, refresh after.
//
// One code path serves both. A fresh install has no watermark, so the query
// carries no lower bound and reads the whole collection; a later launch reads
// MAX(last_verified) out of the local table and asks Firestore only for
// documents at or after it. Hydrate is refresh with an empty watermark, which
// is why there is no second function for it: two paths would be free to
// diverge, and the fresh-install path is the one Rules.md Section 5 calls the
// one most likely to be quietly broken.
//
// The comparison is `>=` and never `>`. lastVerified is a date-only string
// such as 2026-08-16, so `>` silently skips any document edited on the same
// day the device last refreshed -- the normal case while the dataset is still
// being built. `>=` re-reads that day's cohort instead, which costs a handful
// of reads and is why every write below is an upsert rather than an insert.
//
// There is no remote version document. The canonical schema defines four
// top-level paths and none of them is a version or meta path, and
// firestore.rules denies anything it does not name, so freshness has to come
// from a field that already exists. lastVerified is canonical provenance on
// all three reference collections.
//
// ponytail: a watermark cannot see a DELETED document. Accepted while the
// catalogue only grows before the demo; a document count compared against the
// local row count would catch it if the dataset ever starts shrinking.

import 'package:cloud_firestore/cloud_firestore.dart';
// drift and cloud_firestore both export `Query`, and the one this file
// wants is Firestore's. Same shape as the `hide isNull` in the T-101 test.
import 'package:drift/drift.dart' hide Query;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';

/// Returns every document in [collection] whose `lastVerified` is at or after
/// [since], or the whole collection when [since] is null.
///
/// Each map is the document's own fields plus its id under `'id'` -- the exact
/// shape the files in firestore-seed/seed-data/ already have, so a test
/// fixture can be copied out of one verbatim. `'id'` rather than `vehicleId`
/// on purpose: schema v1.1 Section 9 lists an inner `vehicleId` field as a
/// removed structure, and seed.js strips `id` before writing for that reason.
typedef ReferenceFetcher =
    Future<List<Map<String, dynamic>>> Function(
      String collection,
      String? since,
    );

/// The real fetcher, and the only Firestore in this file.
///
/// Left a plain function rather than folded into the hydrator so the hydrator
/// can be tested against a stub without adding a Firestore fake to
/// pubspec.yaml. What is worth protecting with tests is the watermark
/// arithmetic and the NOT NULL column mapping below, not these four lines.
Future<List<Map<String, dynamic>>> firestoreReferenceFetcher(
  String collection,
  String? since,
) async {
  Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
    collection,
  );
  if (since != null) {
    query = query.where('lastVerified', isGreaterThanOrEqualTo: since);
  }
  final QuerySnapshot<Map<String, dynamic>> snapshot = await query.get();
  return snapshot.docs
      .map(
        (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
            <String, dynamic>{'id': doc.id, ...doc.data()},
      )
      .toList();
}

/// Firestore hands a whole number back as an int, so a bare `as double` cast
/// throws on 400 while succeeding on 398.63 (Architecture.md Section 3). Both
/// seeded displacements happen to be non-whole, which is precisely why this
/// would have survived to the day the real dataset arrived.
double _asDouble(Object? value) => (value as num).toDouble();

int _asInt(Object? value) => (value as num).toInt();

int? _asIntOrNull(Object? value) => (value as num?)?.toInt();

class ReferenceDataHydrator {
  ReferenceDataHydrator(this._db, this._fetch);

  final AppDatabase _db;
  final ReferenceFetcher _fetch;

  /// Reads the three reference collections and writes whatever changed.
  ///
  /// Returns normally and writes nothing when the network is unavailable. The
  /// reference tables are a cache that still holds the previous launch's
  /// contents, so a failed refresh must not surface as an error or block a
  /// read -- that is T-102's own Check, and T-107 guarantees only a first
  /// launch genuinely needs the network.
  Future<void> refresh() async {
    final List<Map<String, dynamic>> vehicles;
    final List<Map<String, dynamic>> rules;
    final List<Map<String, dynamic>> warranties;

    // Only the network reads are tolerated failing, and only `on Exception`:
    // a FirebaseException is one, while a bad cast in the mapping below is a
    // TypeError and escapes on purpose. Swallowing that too would leave the
    // tables quietly half-filled and look like a working app.
    try {
      vehicles = await _fetch('vehicles', await _vehiclesWatermark());
      rules = await _fetch('serviceIntervalRules', await _rulesWatermark());
      warranties = await _fetch('warrantyRules', await _warrantyWatermark());
    } on Exception catch (error) {
      debugPrint('Reference refresh skipped, keeping local cache: $error');
      return;
    }

    // One transaction across all three, so a failure part-way cannot leave a
    // vehicle without its service rules. The fetches deliberately happen
    // above it rather than inside: a network call inside a transaction holds
    // the write lock for as long as the network takes.
    await _db.transaction(() async {
      for (final Map<String, dynamic> row in vehicles) {
        await _db
            .into(_db.vehicles)
            .insertOnConflictUpdate(
              VehiclesCompanion.insert(
                vehicleId: row['id'] as String,
                brand: row['brand'] as String,
                model: row['model'] as String,
                variant: Value(row['variant'] as String?),
                category: row['category'] as String,
                engineDisplacement: _asDouble(row['engineDisplacement']),
                fuelType: row['fuelType'] as String,
                emissionStandard: row['emissionStandard'] as String,
                buildType: row['buildType'] as String,
                buildTypeSourceText: Value(
                  row['buildTypeSourceText'] as String?,
                ),
                generation: row['generation'] as String,
                productionFrom: _asInt(row['productionFrom']),
                productionTo: Value(_asIntOrNull(row['productionTo'])),
                market: row['market'] as String,
                status: row['status'] as String,
                manufacturerModelCode: Value(
                  row['manufacturerModelCode'] as String?,
                ),
                verificationStatus: row['verificationStatus'] as String,
                source: row['source'] as Map<String, dynamic>,
                lastVerified: row['lastVerified'] as String,
              ),
            );
      }

      for (final Map<String, dynamic> row in rules) {
        await _db
            .into(_db.serviceIntervalRules)
            .insertOnConflictUpdate(
              ServiceIntervalRulesCompanion.insert(
                vehicleId: row['id'] as String,
                costTier: row['costTier'] as String,
                serviceSchedule: row['serviceSchedule'] as List<dynamic>,
                source: row['source'] as Map<String, dynamic>,
                lastVerified: row['lastVerified'] as String,
              ),
            );
      }

      for (final Map<String, dynamic> row in warranties) {
        await _db
            .into(_db.warrantyRules)
            .insertOnConflictUpdate(
              WarrantyRulesCompanion.insert(
                brandId: row['id'] as String,
                brand: row['brand'] as String,
                warrantyPeriodMonths: Value(
                  _asIntOrNull(row['warrantyPeriodMonths']),
                ),
                warrantyPeriodKm: Value(_asIntOrNull(row['warrantyPeriodKm'])),
                paidServiceWindowDays: Value(
                  _asIntOrNull(row['paidServiceWindowDays']),
                ),
                disclaimerNote: row['disclaimerNote'] as String,
                conditions: row['conditions'] as List<dynamic>,
                source: row['source'] as Map<String, dynamic>,
                lastVerified: row['lastVerified'] as String,
              ),
            );
      }
    });
  }

  // MAX over an empty table is one row holding NULL, which is what makes a
  // fresh install fall out of the same code path as a refresh. The SQL is
  // literal in all three, with nothing interpolated into it.
  Future<String?> _vehiclesWatermark() =>
      _watermark('SELECT MAX(last_verified) AS m FROM vehicles');

  Future<String?> _rulesWatermark() =>
      _watermark('SELECT MAX(last_verified) AS m FROM service_interval_rules');

  Future<String?> _warrantyWatermark() =>
      _watermark('SELECT MAX(last_verified) AS m FROM warranty_rules');

  Future<String?> _watermark(String sql) async {
    final QueryRow row = await _db.customSelect(sql).getSingle();
    return row.readNullable<String>('m');
  }
}

final referenceDataHydratorProvider = Provider<ReferenceDataHydrator>((ref) {
  return ReferenceDataHydrator(
    ref.watch(appDatabaseProvider),
    firestoreReferenceFetcher,
  );
});

/// Runs the refresh once per launch, the moment anything reads it.
///
/// Deliberately not keyed on a uid: reference data is the same catalogue for
/// every user. It must still not run before sign-in, because firestore.rules
/// gates all three collections on an authenticated request. This file cannot
/// watch auth state itself -- the pre-commit hook makes any core/ -> features/
/// import an error -- so main.dart reads this from inside the signed-in branch
/// of _AuthGate, the same way and for the same reason it already reads
/// userProfileBootstrapProvider.
final referenceDataRefreshProvider = FutureProvider<void>((ref) async {
  await ref.watch(referenceDataHydratorProvider).refresh();
});
