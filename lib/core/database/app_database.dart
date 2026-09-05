// T-101 — the local reference schema.
//
// T-104 later added the one non-reference table here, `unresolved_bike_captures`
// (schema v2). It lives in core rather than in the Maintenance feature for the
// same reason the three reference tables do: this is where the database is
// defined, and core still imports nothing from any feature.
//
// The local database is the source of truth for this app; Firestore is
// transport only (Architecture.md Section 4). This is therefore the primary
// store, not a mirror of the cloud.
//
// Field names, types and nullability follow the canonical schema at
// data-handoff/MainStnd_Firestore_Schema_v1.1.docx, NOT the two rows in
// firestore-seed/seed-data/. Three fields are nullable in the schema while
// being populated in both seeded rows -- Vehicles.variant,
// WarrantyRules.warrantyPeriodMonths and WarrantyRules.paidServiceWindowDays.
// Inferring nullability from the seed data would reject legitimate data on the
// day the real dataset arrives.

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The nested `source` provenance map, held as JSON text.
///
/// Kept as JSON rather than promoted to its own table deliberately:
/// `vehicles.source` carries `sourcePage` as a number while the other two
/// collections carry `sourcePages` as an array, so one shared table would need
/// a column meaning two different things. Nothing queries inside it.
class JsonMapConverter extends TypeConverter<Map<String, dynamic>, String> {
  const JsonMapConverter();

  @override
  Map<String, dynamic> fromSql(String fromDb) =>
      jsonDecode(fromDb) as Map<String, dynamic>;

  @override
  String toSql(Map<String, dynamic> value) => jsonEncode(value);
}

/// The nested arrays -- `serviceSchedule` and `conditions` -- held as JSON
/// text. The repository layer decodes them into domain models (T-102), which
/// is also why the element type stays `dynamic`: `core/` must not import a
/// feature's models.
class JsonListConverter extends TypeConverter<List<dynamic>, String> {
  const JsonListConverter();

  @override
  List<dynamic> fromSql(String fromDb) => jsonDecode(fromDb) as List<dynamic>;

  @override
  String toSql(List<dynamic> value) => jsonEncode(value);
}

/// `vehicles/{vehicleId}` -- the canonical vehicle master.
///
/// Row class is `VehicleRow`, leaving the name `Vehicle` free for the domain
/// model a later ticket adds.
@DataClassName('VehicleRow')
class Vehicles extends Table {
  /// The Firestore document ID itself. Schema v1.1 Section 9 lists a
  /// duplicate `vehicleId` field inside the document as a removed structure,
  /// and seed.js strips `id` before writing for exactly that reason -- so this
  /// is the primary key, never a column alongside one.
  TextColumn get vehicleId => text()();

  TextColumn get brand => text()();
  TextColumn get model => text()();

  /// Nullable per schema v1.1 Section 2, though both seeded rows carry
  /// "Standard".
  TextColumn get variant => text().nullable()();

  TextColumn get category => text()();

  /// Exact displacement in cc, so real rather than integer: 398.63, 199.5.
  RealColumn get engineDisplacement => real()();

  TextColumn get fuelType => text()();
  TextColumn get emissionStandard => text()();
  TextColumn get buildType => text()();
  TextColumn get buildTypeSourceText => text().nullable()();
  TextColumn get generation => text()();

  /// Year of first production. Schema v1.1 types this "number/date"; the seed
  /// data uses a plain year, so integer.
  IntColumn get productionFrom => integer()();

  /// Null for a model still in production.
  IntColumn get productionTo => integer().nullable()();

  TextColumn get market => text()();
  TextColumn get status => text()();
  TextColumn get manufacturerModelCode => text().nullable()();
  TextColumn get verificationStatus => text()();

  /// Provenance, non-nullable now rather than in T-112: that ticket requires
  /// both provenance fields non-nullable in the schema and lands in this same
  /// phase, so adding the columns here avoids a migration inside one week.
  TextColumn get source => text().map(const JsonMapConverter())();

  /// ISO date, e.g. 2026-08-16. Text rather than a timestamp because the value
  /// is date-only in Firestore; a timestamp column would invent a time of day
  /// and a timezone the source never stated.
  TextColumn get lastVerified => text()();

  @override
  Set<Column<Object>> get primaryKey => {vehicleId};
}

/// `serviceIntervalRules/{vehicleId}` -- manufacturer-derived schedules.
/// Read-only to clients in Firestore (`allow write: if false`).
@DataClassName('ServiceIntervalRuleRow')
class ServiceIntervalRules extends Table {
  /// The document ID is the exact vehicleId, not a duplicated field.
  TextColumn get vehicleId => text()();

  /// economy | mid-range | premium. Required, deliberately unlike the four
  /// nullable fields nearby, and NOT relaxed to nullable to make stale data
  /// parse -- fix the data instead.
  ///
  /// No CHECK constraint on the allowed set, on purpose: T-103 exercises its
  /// typed failure against a fixture holding a bad tier such as `medium`, and
  /// a database-level CHECK would reject that row before the parse layer ever
  /// saw it, making the failure path untestable through this database.
  TextColumn get costTier => text()();

  TextColumn get serviceSchedule => text().map(const JsonListConverter())();
  TextColumn get source => text().map(const JsonMapConverter())();
  TextColumn get lastVerified => text()();

  @override
  Set<Column<Object>> get primaryKey => {vehicleId};
}

/// `warrantyRules/{brand}` -- brand-level warranty policy.
@DataClassName('WarrantyRuleRow')
class WarrantyRules extends Table {
  /// The document ID: a brand slug such as `ktm`. Distinct from [brand], the
  /// display form `KTM` -- which is why seed.js keeps `brand` as a real field
  /// here while stripping it from the other two collections. Not duplication.
  TextColumn get brandId => text()();

  TextColumn get brand => text()();

  /// All three of these are nullable per schema v1.1 Section 5, though the two
  /// seeded brands populate months and the paid-service window.
  IntColumn get warrantyPeriodMonths => integer().nullable()();
  IntColumn get warrantyPeriodKm => integer().nullable()();
  IntColumn get paidServiceWindowDays => integer().nullable()();

  TextColumn get disclaimerNote => text()();
  TextColumn get conditions => text().map(const JsonListConverter())();
  TextColumn get source => text().map(const JsonMapConverter())();
  TextColumn get lastVerified => text()();

  @override
  Set<Column<Object>> get primaryKey => {brandId};
}

/// The two capture states. Nothing else is legal: T-104's result type is
/// closed, and `dataIntegrityFailure` never reaches this table at all.
const String captureStatusUnresolved = 'unresolved';
const String captureStatusResolved = 'resolved';

/// The local record of a bike the rider selected legitimately but that the
/// current catalog cannot resolve (T-104 Section 11).
///
/// Local only, and deliberately so: firestore.rules requires a non-empty
/// `vehicleId` on every bike create and freezes it on update, so there is no
/// legal cloud representation for a capture. It never leaves the device.
///
/// The field set is Section 11 plus Section 12's mutations and nothing else.
/// No reference-data version, no hydration watermark, no `lastVerified`
/// provenance -- Section 12 forbids all three, which is also why there is no
/// `capturedAt`: nothing in the ticket reads one.
@DataClassName('UnresolvedBikeCaptureRow')
class UnresolvedBikeCaptures extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Exactly what the rider supplied, preserved even when the catalog has no
  /// such brand or model. Never replaced with null.
  TextColumn get brand => text()();
  TextColumn get model => text()();

  /// The effective, canonical variant -- `Standard` when Section 2's fallback
  /// fired.
  TextColumn get variant => text()();

  /// The rider's original non-Standard variant, set only when the fallback
  /// fired, null otherwise.
  TextColumn get requestedVariant => text().nullable()();

  IntColumn get selectedYear => integer()();

  /// The canonical catalog displacement, or null for "I don't know".
  RealColumn get displacement => real().nullable()();

  TextColumn get status => text()();

  /// Null while unresolved, and the real resolved id afterwards. Never a
  /// fabricated value -- the CHECK below is what makes that a database rule
  /// rather than a convention.
  TextColumn get vehicleId => text().nullable()();

  DateTimeColumn get resolvedAt => dateTime().nullable()();

  @override
  List<String> get customConstraints => <String>[
    // Spelled out rather than interpolated from the two consts above:
    // drift_dev can only statically verify a custom constraint given as a
    // constant string literal. The consts stay the repository-side source of
    // truth, and UnresolvedCaptureRepository's positive paths run them against
    // this CHECK on every write -- create() inserts captureStatusUnresolved
    // with a null vehicleId, markResolved() updates to captureStatusResolved
    // with a real one -- so a const that drifted from this literal would fail
    // those writes rather than pass unnoticed.
    "CHECK ((status = 'unresolved' AND vehicle_id IS NULL) OR (status = 'resolved' AND vehicle_id IS NOT NULL))",
  ];
}

@DriftDatabase(
  tables: [
    Vehicles,
    ServiceIntervalRules,
    WarrantyRules,
    UnresolvedBikeCaptures,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Takes its executor so tests can hand it a temporary file and the app can
  /// hand it the real one.
  AppDatabase(super.e);

  /// The app's database: a file in the platform's documents directory.
  AppDatabase.forApp() : super(driftDatabase(name: 'mainstnd'));

  /// v2 adds `unresolved_bike_captures` (T-104). The three reference tables
  /// are untouched by that step.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // Guarded steps, one per version, and no trailing throw. An installed
      // app upgrades through this path and never through onCreate, so every
      // future version adds its own `if (from < n)` step here rather than
      // editing the table definitions alone -- a silent no-op would ship a
      // stale schema to exactly the devices that already have data.
      if (from < 2) {
        await m.createTable(unresolvedBikeCaptures);
      }
    },
  );
}
