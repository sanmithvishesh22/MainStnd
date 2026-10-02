// T-315 — reminder settings screen (widget).
//
// Validation feedback for out-of-range lead times and the actionable
// permission-denied banner. Persistence success itself is covered by the
// repository tests; this pins what the rider sees.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/reminders/data/notification_port.dart';
import 'package:mainstnd/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:mainstnd/features/reminders/presentation/screens/reminder_settings_screen.dart';

import 'fake_reminder_port.dart';

Future<void> pumpSettings(
  WidgetTester tester,
  AppDatabase db,
  FakeReminderPort port,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        reminderNotificationPortProvider.overrideWithValue(port),
      ],
      child: const MaterialApp(
        home: ReminderSettingsScreen(uid: 'uid-1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late AppDatabase db;
  late FakeReminderPort port;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    port = FakeReminderPort();
  });

  tearDown(() => db.close());

  testWidgets('invalid lead time shows validation feedback', (tester) async {
    await pumpSettings(tester, db, port);

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.first, '999');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('Lead times must be whole days between 0 and 365.'),
      findsOneWidget,
    );
    // Nothing persisted through the invalid save.
    expect(await db.select(db.reminderSettings).get(), isEmpty);
  });

  testWidgets('denied notifications show actionable guidance', (
    tester,
  ) async {
    port.permission = const ReminderPermission(
      notificationsGranted: false,
      exactAlarmsGranted: false,
    );
    await pumpSettings(tester, db, port);

    expect(
      find.textContaining('Notifications are disabled for MainStnd'),
      findsOneWidget,
    );
  });

  testWidgets('granted permission shows no banner', (tester) async {
    await pumpSettings(tester, db, port);

    expect(
      find.textContaining('Notifications are disabled for MainStnd'),
      findsNothing,
    );
  });
}
