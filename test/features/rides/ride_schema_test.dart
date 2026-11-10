// T-401 Slice 1 — ride schema foundation tests.
//
// In-memory Drift database, no recorder, no GPS, no sync. Proves the
// v16 data model: ride identity/ownership/lifecycle, deterministic
// point ordering and identity, the T-207 rides counter foundation,
// the T-403 track blob column, wipe/dirty lifecycle membership, and
// the v14 → v15 plus v15 → v16 migrations.

import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  DateTime ts(int year, int month, int day, [int hour = 10]) =>
      DateTime(year, month, day, hour);

  Future<String> insertRide({
    String id = 'ride-1',
    String bikeId = 'bike-1',
    String status = rideStatusRecording,
  }) async {
    await db
        .into(db.rides)
        .insert(
          RidesCompanion.insert(
            id: id,
            bikeId: bikeId,
            status: status,
            startedAt: ts(2026, 9, 20),
            updatedAt: ts(2026, 9, 20),
          ),
        );
    return id;
  }

  Future<void> insertPoint({
    String rideId = 'ride-1',
    required int sequence,
    double latitude = 12.9716,
    double longitude = 77.5946,
  }) {
    return db
        .into(db.ridePoints)
        .insert(
          RidePointsCompanion.insert(
            rideId: rideId,
            sequence: sequence,
            latitude: latitude,
            longitude: longitude,
            providerTimestamp: ts(2026, 9, 20),
            observedAt: ts(2026, 9, 20),
          ),
        );
  }

  Future<List<int>> sequences(String rideId) async {
    final rows = await (db.select(
      db.ridePoints,
    )..where((t) => t.rideId.equals(rideId))
      ..orderBy([(t) => OrderingTerm(expression: t.sequence)]))
        .get();
    return [for (final row in rows) row.sequence];
  }

  test('fresh open creates the ride tables at version 16', () async {
    await db.customSelect('SELECT 1').get();

    expect(db.schemaVersion, 16);
    final tables = (await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table'",
            )
            .get())
        .map((r) => r.read<String>('name'))
        .toList();
    expect(tables, containsAll(<String>['rides', 'ride_points']));
  });

  test('a ride carries identity, bike, status and safe defaults', () async {
    await insertRide();

    final row = await (db.select(
      db.rides,
    )..where((t) => t.id.equals('ride-1'))).getSingle();
    expect(row.bikeId, 'bike-1');
    expect(row.status, rideStatusRecording);
    expect(row.startedAt, ts(2026, 9, 20));
    expect(row.endedAt, isNull);
    expect(row.distanceKm, isNull);
    expect(row.pointCount, 0);
    expect(row.pendingSync, isTrue);
    expect(row.retryCount, 0);
    expect(row.authoritativeUpdatedAt, isNull);
  });

  test('lifecycle states persist for T-401/T-402', () async {
    await insertRide();
    for (final status in [
      rideStatusRecording,
      rideStatusInterrupted,
      rideStatusFinalized,
    ]) {
      await (db.update(
        db.rides,
      )..where((t) => t.id.equals('ride-1'))).write(
        RidesCompanion(status: Value(status)),
      );
      final row = await (db.select(
        db.rides,
      )..where((t) => t.id.equals('ride-1'))).getSingle();
      expect(row.status, status);
    }
  });

  test('points inserted out of order read back in sequence order', () async {
    await insertRide();
    await insertPoint(sequence: 3);
    await insertPoint(sequence: 1);
    await insertPoint(sequence: 2);

    expect(await sequences('ride-1'), [1, 2, 3]);
  });

  test('duplicate ride-plus-sequence identity is rejected', () async {
    await insertRide();
    await insertPoint(sequence: 1);

    await expectLater(insertPoint(sequence: 1), throwsA(isA<Exception>()));
    expect(await sequences('ride-1'), [1]);
  });

  test('sequences are per-ride: same number on another ride is fine',
      () async {
    await insertRide(id: 'ride-1');
    await insertRide(id: 'ride-2');
    await insertPoint(rideId: 'ride-1', sequence: 1);
    await insertPoint(rideId: 'ride-2', sequence: 1);

    expect(await sequences('ride-1'), [1]);
    expect(await sequences('ride-2'), [1]);
  });

  test('a point stores fix timing, accuracy and altitude, never speed',
      () async {
    await insertRide();
    await db
        .into(db.ridePoints)
        .insert(
          RidePointsCompanion.insert(
            rideId: 'ride-1',
            sequence: 1,
            latitude: 12.9716,
            longitude: 77.5946,
            accuracyMeters: const Value(9.5),
            altitudeMeters: const Value(921.0),
            providerTimestamp: ts(2026, 9, 20, 9),
            observedAt: ts(2026, 9, 20),
          ),
        );

    final row = (await db.select(db.ridePoints).get()).single;
    expect(row.accuracyMeters, 9.5);
    expect(row.altitudeMeters, 921.0);
    expect(row.providerTimestamp, ts(2026, 9, 20, 9));
    expect(row.observedAt, ts(2026, 9, 20));

    for (final table in ['rides', 'ride_points']) {
      final cols = await db.customSelect('PRAGMA table_info($table)').get();
      final names = cols.map((r) => r.read<String>('name')).toList();
      expect(names, isNot(contains('speed')));
      expect(names, isNot(contains('owner_uid')));
      expect(names, isNot(contains('user_id')));
    }
  });

  test('ridesLogged defaults to 0 and round-trips (T-207 foundation)',
      () async {
    final now = ts(2026, 9, 20);
    await db
        .into(db.riderMetrics)
        .insert(
          RiderMetricsCompanion.insert(ownerUid: 'uid-1', updatedAt: now),
        );

    final row = await (db.select(
      db.riderMetrics,
    )..where((t) => t.ownerUid.equals('uid-1'))).getSingle();
    expect(row.ridesLogged, 0);
    expect(row.fillUpsLogged, 0);
    expect(row.servicesLogged, 0);
  });

  test('pending rides count as dirty; pushed rides do not', () async {
    await insertRide();

    final dirty = await db.dirtyRiderData('uid-1');
    expect(dirty.pendingRides, 1);
    expect(dirty.isDirty, isTrue);

    await (db.update(
      db.rides,
    )..where((t) => t.id.equals('ride-1'))).write(
      const RidesCompanion(pendingSync: Value(false)),
    );
    final clean = await db.dirtyRiderData('uid-1');
    expect(clean.pendingRides, 0);
  });

  test('clearRiderData wipes rides and points with everything else',
      () async {
    await insertRide();
    await insertPoint(sequence: 1);

    await db.runRiderWrite(() => db.clearRiderData(ownerUid: 'uid-1'));

    expect(await db.select(db.rides).get(), isEmpty);
    expect(await db.select(db.ridePoints).get(), isEmpty);
  });

  test('v14 → v15 migration preserves existing data and adds rides',
      () async {
    // A genuine v14 file on disk (same technique as
    // app_database_test.dart): open the current schema, take away the
    // v15 additions, stamp version 14, close, reopen to migrate.
    final tempDir = Directory.systemTemp.createTempSync(
      'mainstnd_ride_migration',
    );
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    AppDatabase openDb() =>
        AppDatabase(NativeDatabase(File('${tempDir.path}/ride.sqlite')));

    final now = ts(2026, 9, 1);
    final v14 = openDb();
    await v14
        .into(v14.fillUps)
        .insert(
          FillUpsCompanion.insert(
            id: 'fillup-1',
            timestamp: now,
            litres: 10.0,
            odometerKm: 5000,
            updatedAt: now,
          ),
        );
    await v14
        .into(v14.riderMetrics)
        .insert(
          RiderMetricsCompanion.insert(
            ownerUid: 'uid-1',
            fillUpsLogged: const Value(2),
            updatedAt: now,
          ),
        );
    await v14.customStatement('DROP TABLE rides');
    await v14.customStatement('DROP TABLE ride_points');
    await v14.customStatement(
      'ALTER TABLE rider_metrics DROP COLUMN rides_logged',
    );
    await v14.customStatement('PRAGMA user_version = 14');
    await v14.close();

    // Reopening runs onUpgrade: the file says 14, the code says 16.
    final upgraded = openDb();
    addTearDown(upgraded.close);
    await upgraded.customSelect('SELECT 1').get();

    final version = await upgraded
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 16);

    // Pre-existing rows survived; the counter backfilled to 0.
    expect(await upgraded.select(upgraded.fillUps).get(), hasLength(1));
    expect(
      (await upgraded.select(upgraded.riderMetrics).getSingle())
          .ridesLogged,
      0,
    );

    // New tables are writable with the v15 schema.
    await upgraded
        .into(upgraded.rides)
        .insert(
          RidesCompanion.insert(
            id: 'ride-1',
            bikeId: 'bike-1',
            status: rideStatusRecording,
            startedAt: now,
            updatedAt: now,
          ),
        );
    await upgraded
        .into(upgraded.ridePoints)
        .insert(
          RidePointsCompanion.insert(
            rideId: 'ride-1',
            sequence: 1,
            latitude: 12.9716,
            longitude: 77.5946,
            providerTimestamp: now,
            observedAt: now,
          ),
        );
    expect(await upgraded.select(upgraded.rides).get(), hasLength(1));
    expect(await upgraded.select(upgraded.ridePoints).get(), hasLength(1));
  });

  test('v15 → v16 migration adds track_blob and preserves rides', () async {
    // A genuine v15 file on disk: current schema minus the v16 T-403
    // track blob column, stamp version 15, close, reopen to migrate.
    final tempDir = Directory.systemTemp.createTempSync(
      'mainstnd_ride_blob_migration',
    );
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    AppDatabase openDb() =>
        AppDatabase(NativeDatabase(File('${tempDir.path}/ride.sqlite')));

    final now = ts(2026, 9, 1);
    final v15 = openDb();
    await v15
        .into(v15.rides)
        .insert(
          RidesCompanion.insert(
            id: 'ride-1',
            bikeId: 'bike-1',
            status: rideStatusRecording,
            startedAt: now,
            updatedAt: now,
          ),
        );
    await v15.customStatement('ALTER TABLE rides DROP COLUMN track_blob');
    await v15.customStatement('PRAGMA user_version = 15');
    await v15.close();

    // Reopening runs onUpgrade: the file says 15, the code says 16.
    final upgraded = openDb();
    addTearDown(upgraded.close);
    await upgraded.customSelect('SELECT 1').get();

    final version = await upgraded
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.read<int>('user_version'), 16);

    // Pre-existing ride survived with a null blob.
    final rows = await upgraded.select(upgraded.rides).get();
    expect(rows, hasLength(1));
    expect(rows.single.trackBlob, isNull);

    // The new column is writable with the v16 schema.
    await (upgraded.update(
      upgraded.rides,
    )..where((t) => t.id.equals('ride-1'))).write(
      const RidesCompanion(trackBlob: Value('blob')),
    );
    expect(
      (await upgraded.select(upgraded.rides).getSingle()).trackBlob,
      'blob',
    );
  });
}
