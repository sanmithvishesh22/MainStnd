// T-315 — headless boot entry point.
//
// Runs in a background Flutter engine started by the native
// BootReceiver (no UI, no providers, no Firebase): opens the Drift
// database, re-registers the persisted snapshot schedules, closes.
// Must stay free of widget/auth/network dependencies so it runs in a
// bare isolate. Registered with the OS via its callback handle,
// persisted by main() for the receiver to look up.

import 'package:flutter/widgets.dart';

import '../../../core/database/app_database.dart';
import 'plugin_adapter.dart';
import 'reminder_scheduler.dart';

/// Entry invoked headlessly on BOOT_COMPLETED. Do not call directly.
@pragma('vm:entry-point')
Future<void> reminderBootEntry() async {
  WidgetsFlutterBinding.ensureInitialized();
  // NOTE: no DartPluginRegistrant call here on purpose — plugin
  // channels are registered natively by BootReceiver via the
  // build-generated registrant before this entry runs.
  final db = AppDatabase.forApp();
  try {
    final port = PluginReminderNotifications();
    await port.init();
    await ReminderScheduler(db: db, port: port).restoreFromSnapshot();
  } finally {
    await db.close();
  }
}
