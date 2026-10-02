// T-315 — Drift-backed reminder settings repository.
//
// One row per ownerUid; absent row means defaults. Validation rejects
// out-of-range lead days loudly (UI surfaces the message); the
// scheduler only ever reads validated rows or defaults.

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Validated settings value object. Lead days are whole days, 0–365.
class ReminderSettingsValue {
  const ReminderSettingsValue({
    required this.serviceEnabled,
    required this.serviceLeadDays,
    required this.insuranceEnabled,
    required this.insuranceLeadDays,
    required this.pucEnabled,
    required this.pucLeadDays,
    required this.coverageEnabled,
    required this.coverageLeadDays,
  });

  factory ReminderSettingsValue.defaults() => const ReminderSettingsValue(
    serviceEnabled: true,
    serviceLeadDays: 7,
    insuranceEnabled: true,
    insuranceLeadDays: 30,
    pucEnabled: true,
    pucLeadDays: 30,
    coverageEnabled: true,
    coverageLeadDays: 0,
  );

  final bool serviceEnabled;
  final int serviceLeadDays;
  final bool insuranceEnabled;
  final int insuranceLeadDays;
  final bool pucEnabled;
  final int pucLeadDays;
  final bool coverageEnabled;
  final int coverageLeadDays;

  /// Throws [ArgumentError] on the first invalid field.
  static void validate({
    required int serviceLeadDays,
    required int insuranceLeadDays,
    required int pucLeadDays,
    required int coverageLeadDays,
  }) {
    for (final entry in {
      'Service lead time': serviceLeadDays,
      'Insurance lead time': insuranceLeadDays,
      'PUC lead time': pucLeadDays,
      'Coverage lead time': coverageLeadDays,
    }.entries) {
      if (entry.value < 0 || entry.value > 365) {
        throw ArgumentError(
          '${entry.key} must be between 0 and 365 days.',
        );
      }
    }
  }
}

class ReminderSettingsRepository {
  ReminderSettingsRepository(this._db);

  final AppDatabase _db;

  Future<ReminderSettingsValue> load(String ownerUid) async {
    final row =
        await (_db.select(
          _db.reminderSettings,
        )..where((t) => t.ownerUid.equals(ownerUid))).getSingleOrNull();
    if (row == null) return ReminderSettingsValue.defaults();
    return ReminderSettingsValue(
      serviceEnabled: row.serviceEnabled,
      serviceLeadDays: row.serviceLeadDays,
      insuranceEnabled: row.insuranceEnabled,
      insuranceLeadDays: row.insuranceLeadDays,
      pucEnabled: row.pucEnabled,
      pucLeadDays: row.pucLeadDays,
      coverageEnabled: row.coverageEnabled,
      coverageLeadDays: row.coverageLeadDays,
    );
  }

  Future<void> save(String ownerUid, ReminderSettingsValue value) async {
    ReminderSettingsValue.validate(
      serviceLeadDays: value.serviceLeadDays,
      insuranceLeadDays: value.insuranceLeadDays,
      pucLeadDays: value.pucLeadDays,
      coverageLeadDays: value.coverageLeadDays,
    );
    await _db
        .into(_db.reminderSettings)
        .insertOnConflictUpdate(
          ReminderSettingsCompanion.insert(
            ownerUid: ownerUid,
            serviceEnabled: Value(value.serviceEnabled),
            serviceLeadDays: Value(value.serviceLeadDays),
            insuranceEnabled: Value(value.insuranceEnabled),
            insuranceLeadDays: Value(value.insuranceLeadDays),
            pucEnabled: Value(value.pucEnabled),
            pucLeadDays: Value(value.pucLeadDays),
            coverageEnabled: Value(value.coverageEnabled),
            coverageLeadDays: Value(value.coverageLeadDays),
          ),
        );
  }
}
