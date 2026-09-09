// T-201 Slice 3 — fuel feature providers.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../../../core/sync/sync_queue_processor.dart';
import '../../data/fill_up_repository.dart';

final fillUpRepositoryProvider = Provider<FillUpRepository>((ref) {
  return FillUpRepository(ref.watch(appDatabaseProvider));
});

/// The production SyncWriter: a Firestore set() call.
///
/// Injected into [syncQueueProcessorProvider] so tests can substitute a stub
/// by overriding [syncQueueProcessorProvider] directly or by overriding
/// this provider with a no-op writer.
final syncWriterProvider = Provider<SyncWriter>((ref) {
  return (String path, Map<String, dynamic> data) =>
      FirebaseFirestore.instance.doc(path).set(data);
});

final syncQueueProcessorProvider = Provider<SyncQueueProcessor>((ref) {
  return SyncQueueProcessor(
    ref.watch(appDatabaseProvider),
    ref.watch(syncWriterProvider),
  );
});
