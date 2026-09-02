// T-102 -- the app's single database instance.
//
// T-101 built the schema but nothing ever constructed it: AppDatabase.forApp()
// had no caller anywhere in lib/, so the local store was unreachable from the
// running app. This is that caller, and there is deliberately exactly one. A
// Drift database opens a file, and two instances over one file is a locking
// problem rather than a performance one.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// The app's database. Read this; never call `AppDatabase.forApp()` directly.
/// Riverpod builds it once on first read and hands the same instance to every
/// repository afterwards, which is what keeps the single-file rule above true
/// without anyone having to remember it.
///
/// Tests construct `AppDatabase(NativeDatabase.memory())` instead, because
/// `forApp()` reaches for the platform documents directory through
/// path_provider, and that has no plugin implementation under `flutter test`.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.forApp();
  ref.onDispose(db.close);
  return db;
});
