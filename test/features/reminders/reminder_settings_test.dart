// T-315 — Drift-backed reminder settings.
//
// Defaults (7/30/30/0, all enabled), persistence round-trip, enable/disable
// behavior, validation rejects, and per-owner isolation. In-memory Drift,
// no plugin, no network.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/features/reminders/data/reminder_settings_repository.dart';

void main() {
  late AppDatabase db;
  late ReminderSettingsRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = ReminderSettingsRepository(db);
  });

  tearDown(() => db.close());

  test('defaults are 7/30/30/0 with every category enabled', () async {
    final settings = await repo.load('uid-new');
    expect(settings.serviceEnabled, isTrue);
    expect(settings.serviceLeadDays, 7);
    expect(settings.insuranceEnabled, isTrue);
    expect(settings.insuranceLeadDays, 30);
    expect(settings.pucEnabled, isTrue);
    expect(settings.pucLeadDays, 30);
    expect(settings.coverageEnabled, isTrue);
    expect(settings.coverageLeadDays, 0);
  });

  test('save then load round-trips every field', () async {
    const value = ReminderSettingsValue(
      serviceEnabled: false,
      serviceLeadDays: 3,
      insuranceEnabled: false,
      insuranceLeadDays: 10,
      pucEnabled: true,
      pucLeadDays: 5,
      coverageEnabled: false,
      coverageLeadDays: 2,
    );
    await repo.save('uid-1', value);
    final loaded = await repo.load('uid-1');
    expect(loaded.serviceEnabled, isFalse);
    expect(loaded.serviceLeadDays, 3);
    expect(loaded.insuranceEnabled, isFalse);
    expect(loaded.insuranceLeadDays, 10);
    expect(loaded.pucEnabled, isTrue);
    expect(loaded.pucLeadDays, 5);
    expect(loaded.coverageEnabled, isFalse);
    expect(loaded.coverageLeadDays, 2);
  });

  test('a second save replaces the first', () async {
    await repo.save('uid-1', ReminderSettingsValue.defaults());
    await repo.save(
      'uid-1',
      const ReminderSettingsValue(
        serviceEnabled: true,
        serviceLeadDays: 1,
        insuranceEnabled: true,
        insuranceLeadDays: 1,
        pucEnabled: true,
        pucLeadDays: 1,
        coverageEnabled: true,
        coverageLeadDays: 1,
      ),
    );
    expect((await repo.load('uid-1')).serviceLeadDays, 1);
  });

  test('negative lead times are rejected and persist nothing', () async {
    await expectLater(
      repo.save(
        'uid-1',
        const ReminderSettingsValue(
          serviceEnabled: true,
          serviceLeadDays: -1,
          insuranceEnabled: true,
          insuranceLeadDays: 30,
          pucEnabled: true,
          pucLeadDays: 30,
          coverageEnabled: true,
          coverageLeadDays: 0,
        ),
      ),
      throwsArgumentError,
    );
    // Absent row still reads as defaults: the failed save wrote nothing.
    expect((await repo.load('uid-1')).serviceLeadDays, 7);
  });

  test('lead times above 365 are rejected', () async {
    await expectLater(
      repo.save(
        'uid-1',
        const ReminderSettingsValue(
          serviceEnabled: true,
          serviceLeadDays: 7,
          insuranceEnabled: true,
          insuranceLeadDays: 366,
          pucEnabled: true,
          pucLeadDays: 30,
          coverageEnabled: true,
          coverageLeadDays: 0,
        ),
      ),
      throwsArgumentError,
    );
  });

  test('boundary values 0 and 365 are accepted', () async {
    await repo.save(
      'uid-1',
      const ReminderSettingsValue(
        serviceEnabled: true,
        serviceLeadDays: 0,
        insuranceEnabled: true,
        insuranceLeadDays: 365,
        pucEnabled: true,
        pucLeadDays: 0,
        coverageEnabled: true,
        coverageLeadDays: 365,
      ),
    );
    final loaded = await repo.load('uid-1');
    expect(loaded.serviceLeadDays, 0);
    expect(loaded.insuranceLeadDays, 365);
  });

  test('settings are isolated per owner', () async {
    await repo.save(
      'uid-1',
      const ReminderSettingsValue(
        serviceEnabled: false,
        serviceLeadDays: 1,
        insuranceEnabled: true,
        insuranceLeadDays: 30,
        pucEnabled: true,
        pucLeadDays: 30,
        coverageEnabled: true,
        coverageLeadDays: 0,
      ),
    );
    final other = await repo.load('uid-2');
    expect(other.serviceEnabled, isTrue);
    expect(other.serviceLeadDays, 7);
  });
}
