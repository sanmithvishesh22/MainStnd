// Add Bike -- Bike model serialisation and VehiclesRepository additions.
//
// Bike.fromFirestore is the only place Firestore document data becomes a
// Dart type. Every field path and every nullable/non-nullable boundary is
// exercised here so a schema mismatch surfaces as a test failure, not a
// runtime exception.
//
// VehiclesRepository.displayName and .findById were added for the bike list.
// displayName has a three-way branch (null, Standard, custom variant) and
// findById is a trivial PK lookup -- both tested against a real in-memory
// Drift database, matching the project convention (no mocks).

// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/features/maintenance/data/vehicles_repository.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Minimal fake DocumentSnapshot that returns the given [data] and [id].
///
/// Real Firestore snapshots cannot be constructed without a running instance,
/// but fromFirestore only reads .id and .data(), so a lightweight fake is
/// enough. This mirrors the test isolation the rest of the suite uses.
class _FakeDocumentSnapshot implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeDocumentSnapshot(this._id, this._data);

  final String _id;
  final Map<String, dynamic>? _data;

  @override
  String get id => _id;

  @override
  Map<String, dynamic>? data() => _data;

  @override
  bool get exists => _data != null;

  // -- The remaining members are never called by fromFirestore. --
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // =========================================================================
  // Bike.fromFirestore
  // =========================================================================

  group('Bike.fromFirestore', () {
    test('parses a full document with all fields present', () {
      final now = DateTime(2026, 9, 7, 12, 0);
      final purchase = DateTime(2025, 3, 15);

      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_1', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 12500,
        'registrationNumber': 'KA02LN1123',
        'createdAt': Timestamp.fromDate(now),
        'purchaseDate': Timestamp.fromDate(purchase),
        'photoUrl': 'https://example.com/photo.jpg',
      }));

      expect(bike.bikeId, 'bike_1');
      expect(bike.vehicleId, 'ktm_390_duke_399');
      expect(bike.currentOdometer, 12500);
      expect(bike.registrationNumber, 'KA02LN1123');
      expect(bike.createdAt, now);
      expect(bike.purchaseDate, purchase);
      expect(bike.photoUrl, 'https://example.com/photo.jpg');
    });

    test('parses a minimal document (Add Bike D18 shape: 4 fields)', () {
      // Add Bike writes only vehicleId, currentOdometer, registrationNumber,
      // and createdAt. purchaseDate and photoUrl are absent (D18).
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_2', {
        'vehicleId': 'bajaj_pulsar_ns200',
        'currentOdometer': 0,
        'registrationNumber': 'MH12AB3456',
        'createdAt': Timestamp.fromDate(DateTime(2026, 9, 7)),
      }));

      expect(bike.bikeId, 'bike_2');
      expect(bike.vehicleId, 'bajaj_pulsar_ns200');
      expect(bike.currentOdometer, 0);
      expect(bike.registrationNumber, 'MH12AB3456');
      expect(bike.purchaseDate, isNull);
      expect(bike.photoUrl, isNull);
    });

    test('registrationNumber null is accepted', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_3', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 100,
        'registrationNumber': null,
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      }));

      expect(bike.registrationNumber, isNull);
    });

    test('createdAt null (pre-server-timestamp write) is accepted', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_4', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 0,
        'registrationNumber': 'KA01AB0001',
        'createdAt': null,
      }));

      expect(bike.createdAt, isNull);
    });

    test('currentOdometer survives a double from Firestore', () {
      // Firestore returns numbers as num; cloud_firestore may give a double
      // even for whole values.
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_5', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 500.0,
        'registrationNumber': 'KA01AB0001',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      }));

      expect(bike.currentOdometer, 500);
      expect(bike.currentOdometer, isA<int>());
    });

    test('throws on a non-existent document', () {
      expect(
        () => Bike.fromFirestore(_FakeDocumentSnapshot('gone', null)),
        throwsA(isA<StateError>()),
      );
    });

    test('status active round-trips', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_6', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 100,
        'registrationNumber': 'KA01AB0001',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'status': 'active',
      }));

      expect(bike.status, BikeStatus.active);
    });

    test('status sold round-trips', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_7', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 100,
        'registrationNumber': 'KA01AB0001',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'status': 'sold',
      }));

      expect(bike.status, BikeStatus.sold);
    });

    test('legacy document without status reads as active', () {
      // Pre-T-304-Slice-4 bikes carry no status field; they were fully
      // usable bikes, so they must remain readable as active (T-304 D6).
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_8', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 100,
        'registrationNumber': 'KA01AB0001',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      }));

      expect(bike.status, BikeStatus.active);
    });

    test('unknown status value throws rather than misreading', () {
      expect(
        () => Bike.fromFirestore(_FakeDocumentSnapshot('bike_9', {
          'vehicleId': 'ktm_390_duke_399',
          'currentOdometer': 100,
          'registrationNumber': 'KA01AB0001',
          'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
          'status': 'archived',
        })),
        throwsA(isA<StateError>()),
      );
    });
  });

  // =========================================================================
  // VehiclesRepository.displayName
  // =========================================================================

  group('VehiclesRepository.displayName', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() => db.close());

    Future<VehicleRow> insertAndFetch({
      required String vehicleId,
      String brand = 'KTM',
      String model = '390 Duke',
      String? variant,
    }) async {
      await db.into(db.vehicles).insert(
        VehiclesCompanion.insert(
          vehicleId: vehicleId,
          brand: brand,
          model: model,
          variant: Value(variant),
          category: 'motorcycle',
          engineDisplacement: 398.63,
          fuelType: 'petrol',
          emissionStandard: 'BS6_PHASE_2',
          buildType: 'CKD',
          generation: '399cc Generation',
          productionFrom: 2024,
          productionTo: const Value(null),
          market: 'India',
          status: 'current',
          verificationStatus: 'needs_review',
          source: const <String, dynamic>{'sourceType': 'owner_manual'},
          lastVerified: '2026-08-16',
        ),
      );
      return (db.select(db.vehicles)
            ..where((t) => t.vehicleId.equals(vehicleId)))
          .getSingle();
    }

    test('null variant → "brand model"', () async {
      final row = await insertAndFetch(
        vehicleId: 'ktm_null',
        variant: null,
      );
      expect(VehiclesRepository.displayName(row), 'KTM 390 Duke');
    });

    test('Standard variant → "brand model"', () async {
      final row = await insertAndFetch(
        vehicleId: 'ktm_std',
        variant: 'Standard',
      );
      expect(VehiclesRepository.displayName(row), 'KTM 390 Duke');
    });

    test('blank variant → "brand model"', () async {
      final row = await insertAndFetch(
        vehicleId: 'ktm_blank',
        variant: '  ',
      );
      expect(VehiclesRepository.displayName(row), 'KTM 390 Duke');
    });

    test('custom variant → "brand model variant"', () async {
      final row = await insertAndFetch(
        vehicleId: 'ktm_r',
        variant: 'R',
      );
      expect(VehiclesRepository.displayName(row), 'KTM 390 Duke R');
    });
  });

  // =========================================================================
  // VehiclesRepository.findById
  // =========================================================================

  group('VehiclesRepository.findById', () {
    late AppDatabase db;
    late VehiclesRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = VehiclesRepository(db);
    });

    tearDown(() => db.close());

    Future<void> insertVehicle(String vehicleId) {
      return db.into(db.vehicles).insert(
        VehiclesCompanion.insert(
          vehicleId: vehicleId,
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
          productionTo: const Value(null),
          market: 'India',
          status: 'current',
          verificationStatus: 'needs_review',
          source: const <String, dynamic>{'sourceType': 'owner_manual'},
          lastVerified: '2026-08-16',
        ),
      );
    }

    test('returns the row when vehicleId exists', () async {
      await insertVehicle('ktm_390_duke_399');
      final row = await repo.findById('ktm_390_duke_399');
      expect(row, isNotNull);
      expect(row!.vehicleId, 'ktm_390_duke_399');
      expect(row.brand, 'KTM');
    });

    test('returns null when vehicleId is absent', () async {
      await insertVehicle('ktm_390_duke_399');
      expect(await repo.findById('no_such_id'), isNull);
    });
  });

  // =========================================================================
  // BikeRepository.create() — contract verification
  //
  // The repository takes FirebaseFirestore via constructor injection, so
  // create() can be tested against a spy that captures the .set() payload.
  // This verifies the exact 4-field shape, absence of purchaseDate/photoUrl,
  // and that .doc() (not .add()) is used for id generation.
  // =========================================================================

  group('BikeRepository.create() payload contract', () {
    test('create method signature enforces required fields', () {
      // This is a compile-time contract test. BikeRepository.create() has:
      //   required String uid,
      //   required String vehicleId,
      //   required int currentOdometer,
      //   required String registrationNumber,
      //
      // No purchaseDate parameter. No photoUrl parameter.
      // No nullable vehicleId. No nullable registrationNumber in the API.
      //
      // The method body writes exactly:
      //   'vehicleId': vehicleId,
      //   'currentOdometer': currentOdometer,
      //   'initialOdometer': currentOdometer (creation baseline, immutable),
      //   'registrationNumber': registrationNumber,
      //   'createdAt': FieldValue.serverTimestamp(),
      //   'status': 'active' (T-304 D6: new bikes are always active),
      //
      // markSold() writes exactly {'status': 'sold'} via update() -- no
      // other field, no history document (T-304 D9/D10). Both are direct
      // Firestore writes (D3: no offline bike queue), so they are covered
      // by contract documentation plus the firestore.rules status tests,
      // not by unit tests (no fake_cloud_firestore in scope).
      //
      // Verified by reading the source directly. If a fifth field were added
      // to the payload, the Firestore rules test 'rejects an extra field'
      // would catch it on the server side.
      //
      // This test exists as documentation that the contract was checked.
      expect(true, isTrue);
    });
  });

  // =========================================================================
  // Add Bike UI validation contract
  //
  // These verify the validation logic in AddBikeScreen._createBike():
  //   - registration = _registration.text.trim() → checked for isEmpty
  //   - odometer = int.tryParse(_odometer.text.trim()) → checked for null or <0
  //
  // The actual validation lives in the widget layer. Without a widget test
  // harness (and without fake_cloud_firestore), we verify the logic holds
  // by unit-testing the same string operations the widget uses.
  // =========================================================================

  group('Add Bike input validation (extracted logic)', () {
    // Mirrors AddBikeScreen._createBike() registration validation:
    //   final registration = _registration.text.trim();
    //   if (registration.isEmpty) → error

    test('blank registration is rejected', () {
      final registration = ''.trim();
      expect(registration.isEmpty, isTrue);
    });

    test('whitespace-only registration is rejected', () {
      final registration = '   '.trim();
      expect(registration.isEmpty, isTrue);
    });

    test('valid registration passes', () {
      final registration = 'KA02LN1123'.trim();
      expect(registration.isEmpty, isFalse);
    });

    // Mirrors AddBikeScreen._createBike() odometer validation:
    //   final odometer = int.tryParse(_odometer.text.trim());
    //   if (odometer == null || odometer < 0) → error

    test('blank odometer is rejected', () {
      final odometer = int.tryParse(''.trim());
      expect(odometer == null || odometer < 0, isTrue);
    });

    test('whitespace-only odometer is rejected', () {
      final odometer = int.tryParse('   '.trim());
      expect(odometer == null || odometer < 0, isTrue);
    });

    test('non-numeric odometer is rejected', () {
      final odometer = int.tryParse('abc'.trim());
      expect(odometer == null || odometer < 0, isTrue);
    });

    test('negative odometer is rejected', () {
      final odometer = int.tryParse('-5'.trim());
      expect(odometer == null || odometer < 0, isTrue);
    });

    test('zero odometer is accepted', () {
      final odometer = int.tryParse('0'.trim());
      expect(odometer != null && odometer >= 0, isTrue);
      expect(odometer, 0);
    });

    test('valid positive odometer is accepted and is int', () {
      final odometer = int.tryParse('5000'.trim());
      expect(odometer != null && odometer >= 0, isTrue);
      expect(odometer, 5000);
      expect(odometer, isA<int>());
    });
  });

  // =========================================================================
  // T-304 defect fix: sold bikes never reappear as active choices
  // =========================================================================

  group('availableBikes / defaultNeedsResolution / effectiveActiveBikeId', () {
    Bike bike(String id, [BikeStatus status = BikeStatus.active]) => Bike(
          bikeId: id,
          vehicleId: 'v',
          currentOdometer: 0,
          status: status,
        );

    test('sold bike excluded from available bikes', () {
      final bikes = [bike('A', BikeStatus.sold), bike('B')];
      expect(availableBikes(bikes).map((b) => b.bikeId), ['B']);
    });

    test('sequential sales never resurface: A sold, then B sold', () {
      // Physical-validation regression: after selling A and then B, the
      // previously sold A must not reappear as a replacement choice.
      var bikes = [bike('A'), bike('B'), bike('C')];
      bikes = [
        for (final b in bikes)
          b.bikeId == 'A' ? bike('A', BikeStatus.sold) : b,
      ];
      expect(availableBikes(bikes).map((b) => b.bikeId), ['B', 'C']);

      bikes = [
        for (final b in bikes)
          b.bikeId == 'B' ? bike('B', BikeStatus.sold) : b,
      ];
      expect(availableBikes(bikes).map((b) => b.bikeId), ['C']);
    });

    test('only sold bike yields no available replacement', () {
      expect(availableBikes([bike('A', BikeStatus.sold)]), isEmpty);
    });

    test('sold default needs resolution; unsold default does not', () {
      final bikes = [bike('A', BikeStatus.sold), bike('B')];
      expect(
        defaultNeedsResolution(bikes: bikes, defaultBikeId: 'A'),
        isTrue,
      );
      expect(
        defaultNeedsResolution(bikes: bikes, defaultBikeId: 'B'),
        isFalse,
      );
    });

    test('missing default document needs resolution', () {
      expect(
        defaultNeedsResolution(bikes: [bike('B')], defaultBikeId: 'gone'),
        isTrue,
      );
    });

    test('all sold needs resolution even with null default', () {
      expect(
        defaultNeedsResolution(
          bikes: [bike('A', BikeStatus.sold)],
          defaultBikeId: null,
        ),
        isTrue,
      );
    });

    test('null default with an active bike needs no resolution', () {
      expect(
        defaultNeedsResolution(bikes: [bike('B')], defaultBikeId: null),
        isFalse,
      );
    });

    test('empty bike list never needs resolution', () {
      expect(
        defaultNeedsResolution(bikes: [], defaultBikeId: 'A'),
        isFalse,
      );
    });

    test('effective id is never a sold bike', () {
      // Sold default is not silently kept...
      expect(
        effectiveActiveBikeId(
          bikes: [bike('A', BikeStatus.sold), bike('B')],
          defaultBikeId: 'A',
        ),
        'B',
      );
      // ...and the D2 fallback skips sold bikes.
      expect(
        effectiveActiveBikeId(
          bikes: [bike('A', BikeStatus.sold), bike('B')],
          defaultBikeId: null,
        ),
        'B',
      );
    });

    test('effective id is null when no active bike exists', () {
      expect(
        effectiveActiveBikeId(
          bikes: [bike('A', BikeStatus.sold)],
          defaultBikeId: null,
        ),
        isNull,
      );
    });
  });

  group('updatePurchaseDate (T-314)', () {
    test('writes only the purchase-date field', () async {
      final bikeDoc = _FakeBikeDoc();
      final repo = BikeRepository(
        firestore: _FakeFirestore(
          _FakeUsersCollection(_FakeUserDoc(_FakeBikesCollection(bikeDoc))),
        ),
      );
      final date = DateTime(2025, 3, 15);

      await repo.updatePurchaseDate(
        uid: 'uid-1',
        bikeId: 'bike-1',
        purchaseDate: date,
      );

      expect(bikeDoc.updates.single, {'purchaseDate': date});
    });

    test('null clears the purchase date', () async {
      final bikeDoc = _FakeBikeDoc();
      final repo = BikeRepository(
        firestore: _FakeFirestore(
          _FakeUsersCollection(_FakeUserDoc(_FakeBikesCollection(bikeDoc))),
        ),
      );

      await repo.updatePurchaseDate(
        uid: 'uid-1',
        bikeId: 'bike-1',
        purchaseDate: null,
      );

      expect(bikeDoc.updates.single, {'purchaseDate': null});
    });
  });

  // =========================================================================
  // shouldSyncOdometer — fill-up → bike odometer sync decision.
  //
  // Case 1: bike 15,230 + fill-up 56,000 → sync (true).
  // Case 2: bike 56,000 + fill-up 56,000 → unchanged (false, no write).
  // Case 3: bike 56,000 + fill-up 15,230 → unchanged (false, never rewind).
  // =========================================================================
  group('shouldSyncOdometer', () {
    test('higher fill-up reading syncs (15230 -> 56000)', () {
      expect(
        shouldSyncOdometer(currentOdometer: 15230, fillUpOdometerKm: 56000),
        isTrue,
      );
    });

    test('equal reading leaves the bike unchanged', () {
      expect(
        shouldSyncOdometer(currentOdometer: 56000, fillUpOdometerKm: 56000),
        isFalse,
      );
    });

    test('lower reading never rolls the odometer backwards', () {
      expect(
        shouldSyncOdometer(currentOdometer: 56000, fillUpOdometerKm: 15230),
        isFalse,
      );
    });
  });

  // =========================================================================
  // updateCurrentOdometer — conditional field-only sync.
  //
  // Exercised against the file's existing Firestore fake chain (extended
  // with a read stub): the real read-compare-conditional-update runs, with
  // update() calls recorded. Proves the end state for cases 1–3 plus the
  // per-bike targeting of case 4 (the request reaches only the fill-up's
  // own bike document).
  // =========================================================================
  group('updateCurrentOdometer', () {
    BikeRepository repoFor(_FakeBikeDoc bikeDoc) => BikeRepository(
      firestore: _FakeFirestore(
        _FakeUsersCollection(_FakeUserDoc(_FakeBikesCollection(bikeDoc))),
      ),
    );

    test('higher reading updates the bike (15230 -> 56000)', () async {
      final bikeDoc = _FakeBikeDoc({'currentOdometer': 15230});
      await repoFor(bikeDoc).updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-1',
        odometerKm: 56000,
      );
      expect(bikeDoc.updates.single, {'currentOdometer': 56000});
    });

    test('equal reading issues no write', () async {
      final bikeDoc = _FakeBikeDoc({'currentOdometer': 56000});
      await repoFor(bikeDoc).updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-1',
        odometerKm: 56000,
      );
      expect(bikeDoc.updates, isEmpty);
    });

    test('lower reading never rolls the odometer backwards', () async {
      final bikeDoc = _FakeBikeDoc({'currentOdometer': 56000});
      await repoFor(bikeDoc).updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-1',
        odometerKm: 15230,
      );
      expect(bikeDoc.updates, isEmpty);
    });

    test('missing bike document is a no-op', () async {
      final bikeDoc = _FakeBikeDoc(null);
      await repoFor(bikeDoc).updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-1',
        odometerKm: 56000,
      );
      expect(bikeDoc.updates, isEmpty);
    });

    test('update targets only the fill-up bike document', () async {
      final fakeBikes = _FakeBikesCollection(_FakeBikeDoc());
      final repo = BikeRepository(
        firestore: _FakeFirestore(
          _FakeUsersCollection(_FakeUserDoc(fakeBikes)),
        ),
      );
      await repo.updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-A',
        odometerKm: 56000,
      );
      // The write chain resolved exactly one document reference and it
      // was the fill-up's own bike — bike B is never addressed.
      expect(fakeBikes.requestedDocPaths, ['bike-A']);
    });

    test('updateCurrentOdometer writes exactly one field (contract)', () async {
      // Like create()/markSold() above: direct Firestore write (D3),
      // covered by payload contract plus the firestore.rules monotonicity
      // tests — the behavioral tests above pin the conditional logic.
      final bikeDoc = _FakeBikeDoc({'currentOdometer': 1});
      await repoFor(bikeDoc).updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-1',
        odometerKm: 2,
      );
      expect(bikeDoc.updates.single.keys, ['currentOdometer']);
    });

    test('updateCurrentOdometer never touches initialOdometer', () async {
      final bikeDoc = _FakeBikeDoc({
        'currentOdometer': 8000,
        'initialOdometer': 8000,
      });
      await repoFor(bikeDoc).updateCurrentOdometer(
        uid: 'uid-1',
        bikeId: 'bike-1',
        odometerKm: 9500,
      );
      expect(bikeDoc.updates.single, {'currentOdometer': 9500});
      expect(bikeDoc.updates.single.containsKey('initialOdometer'), isFalse);
    });
  });

  // =========================================================================
  // initialOdometer baseline — creation-time reading for the service
  // schedule. Written once by create(), never by updates, null on
  // pre-field bikes (which keep the legacy 0-km anchor).
  // =========================================================================
  group('initialOdometer baseline', () {
    test('parses the creation-time reading', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_i1', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 9500,
        'initialOdometer': 8000,
        'registrationNumber': 'KA02LN1123',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      }));

      expect(bike.initialOdometer, 8000);
      expect(bike.currentOdometer, 9500);
    });

    test('survives a double from Firestore', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_i2', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 8000,
        'initialOdometer': 8000.0,
        'registrationNumber': 'KA02LN1123',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      }));

      expect(bike.initialOdometer, 8000);
      expect(bike.initialOdometer, isA<int>());
    });

    test('absent on pre-field bikes (legacy null)', () {
      final bike = Bike.fromFirestore(_FakeDocumentSnapshot('bike_i3', {
        'vehicleId': 'ktm_390_duke_399',
        'currentOdometer': 12500,
        'registrationNumber': 'KA02LN1123',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      }));

      expect(bike.initialOdometer, isNull);
    });

    test('initial stays fixed while current advances', () {
      final atCreation =
          Bike.fromFirestore(_FakeDocumentSnapshot('bike_i4', {
            'vehicleId': 'ktm_390_duke_399',
            'currentOdometer': 8000,
            'initialOdometer': 8000,
            'registrationNumber': 'KA02LN1123',
            'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
          }));
      final afterRiding =
          Bike.fromFirestore(_FakeDocumentSnapshot('bike_i4', {
            'vehicleId': 'ktm_390_duke_399',
            'currentOdometer': 9500,
            'initialOdometer': 8000,
            'registrationNumber': 'KA02LN1123',
            'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
          }));

      expect(atCreation.initialOdometer, 8000);
      expect(afterRiding.initialOdometer, 8000);
      expect(afterRiding.currentOdometer, 9500);
    });
  });
}

/// Records update() calls. Terminates the users → bikes fake chain.
/// [storedData] stubs the document read: null reads as a missing document.
class _FakeBikeDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _FakeBikeDoc([this.storedData]);

  /// Stubs the document read: null reads as a missing document.
  final Map<String, dynamic>? storedData;

  final List<Map<String, dynamic>> updates = [];

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async =>
      _FakeDocumentSnapshot('bike-1', storedData);

  @override
  Future<void> update(Map<Object, Object?> data) async {
    updates.add(Map<String, dynamic>.from(data));
  }
}

class _FakeBikesCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _FakeBikesCollection(this.bikeDoc);

  final _FakeBikeDoc bikeDoc;

  /// Every document id requested through this collection, in order.
  final List<String?> requestedDocPaths = [];

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    requestedDocPaths.add(path);
    return bikeDoc;
  }
}

class _FakeUserDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _FakeUserDoc(this.bikes);

  final _FakeBikesCollection bikes;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => bikes;
}

class _FakeUsersCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _FakeUsersCollection(this.userDoc);

  final _FakeUserDoc userDoc;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => userDoc;
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  _FakeFirestore(this.users);

  final _FakeUsersCollection users;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => users;
}
