// T-201 Slice 3 — fuel feature providers.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../../core/sync/firestore_sync_writer.dart';
import '../../../../core/sync/sync_drain_coordinator.dart';
import '../../../../core/sync/sync_queue_processor.dart';
import '../../data/fill_up_repository.dart';
import '../../data/mlkit_text_recognizer.dart';
import '../../domain/ocr/fuel_ocr_service.dart';
import '../../domain/ocr/recognized_text.dart';

final fillUpRepositoryProvider = Provider<FillUpRepository>((ref) {
  // Inject the debounced-drain seam (T-201 D4, trigger 1). ref.read (not watch):
  // syncTriggerProvider is an app-scoped singleton that never rebuilds, so the
  // .requestDrain tear-off is captured once and stays valid for the repo's life.
  return FillUpRepository(
    ref.watch(appDatabaseProvider),
    onSyncEnqueued: ref.read(syncTriggerProvider).requestDrain,
  );
});

/// The production SyncWriter: a Firestore set() at the deterministic document
/// path, wrapped with a client deadline and typed-failure translation (T-203).
///
/// Injected into [syncQueueProcessorProvider] so tests can substitute a stub
/// by overriding this provider with a no-op or failing writer.
final syncWriterProvider = Provider<SyncWriter>((ref) => firestoreSyncWriter);

final syncQueueProcessorProvider = Provider<SyncQueueProcessor>((ref) {
  return SyncQueueProcessor(
    ref.watch(appDatabaseProvider),
    ref.watch(syncWriterProvider),
  );
});

/// The explicit seam (T-201 D4, trigger 1) the fill-up write path calls after a
/// write enqueues sync work: `ref.read(syncTriggerProvider).requestDrain()`.
/// The signed-in coordinator in main.dart listens to this and debounces, so
/// repositories never import the drain machinery or call processPending
/// directly. App-scoped: one instance for the container's life.
final syncTriggerProvider = Provider<SyncTrigger>((ref) {
  final trigger = SyncTrigger();
  ref.onDispose(trigger.dispose);
  return trigger;
});

/// On-device text recognizer (Google ML Kit). Held as the domain port so the
/// form/service depend on the interface, not the engine (T-206, D206-44).
final fuelTextRecognizerProvider = Provider<FuelTextRecognizer>((ref) {
  final recognizer = MlKitTextRecognizer();
  ref.onDispose(recognizer.dispose);
  return recognizer;
});

/// The OCR service the fill-up form calls to turn a photo into structured
/// suggestions (T-206). Returns suggestions only — it never writes the DB
/// (D206-46).
final fuelOcrServiceProvider = Provider<FuelOcrService>((ref) {
  return FuelOcrService(ref.watch(fuelTextRecognizerProvider));
});
