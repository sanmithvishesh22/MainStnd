// T-311 — vehicle document local persistence.
//
// Single write entry point: create(). Mirrors FillUpRepository.create
// and ServiceRecordRepository.create deliberately: one runRiderWrite ->
// one transaction -> insert + queue enqueue — then one debounced drain
// request outside the mutex. No counter (T-311 defines none; T-207
// counters stay fill-ups/services only).
//
// Validation is exactly the ticket's single rule: expiry must be after
// issue. The document number rides character-for-character (spaces,
// hyphens, case preserved) with presence required; the type must be one
// of the three known slugs. Insurance requires a claim number. All
// failures throw before any row is written, so the transaction rolls
// back with no document row and no sync queue entry.

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/models/vehicle_document.dart';

const String _entityTypeDocument = 'document';
const String _operationCreate = 'create';
const String _syncStatusPending = 'pending';

/// Thrown by [DocumentRepository.create] when the document fails the
/// ticket's validation. Carries a rider-safe message naming the problem.
class InvalidDocumentException implements Exception {
  const InvalidDocumentException(this.message);

  final String message;

  @override
  String toString() => 'InvalidDocumentException: $message';
}

class DocumentRepository {
  DocumentRepository(this._db, {this.onSyncEnqueued});

  final AppDatabase _db;

  /// Called once after a create() successfully commits, to request a debounced
  /// outbound-sync drain (T-201 D4, trigger 1). Same seam as the fill-up and
  /// service repositories: a plain nullable Dart callback keeps the
  /// repository free of Riverpod, Flutter, and the sync coordinator.
  final void Function()? onSyncEnqueued;

  /// Persists [document] locally and enqueues its push. All writes are
  /// atomic inside one runRiderWrite / transaction.
  ///
  /// [bikeId] is used to construct the Firestore parent path AND is stored
  /// on the rider_documents row itself, so the row stays attributable
  /// after its queue entry drains.
  ///
  /// [ownerUid] is the authenticated rider's Firebase UID, captured now
  /// so the sync worker never has to look it up later.
  Future<void> create({
    required VehicleDocument document,
    required String bikeId,
    required String ownerUid,
  }) async {
    _validate(document);
    await _db.runRiderWrite(() async {
      final now = DateTime.now();

      await _db.transaction(() async {
        // 1. Insert the document row.
        await _db.into(_db.riderDocuments).insert(
          RiderDocumentsCompanion.insert(
            id: document.id,
            bikeId: bikeId,
            docType: document.type.slug,
            docNumber: document.number,
            issueDate: document.issueDate,
            expiryDate: document.expiryDate,
            claimNumber: Value(document.claimNumber),
            issuer: Value(document.issuer),
            photoUrls: Value(List<dynamic>.from(document.photoUrls)),
            updatedAt: now,
          ),
        );

        // 2. Enqueue the document push. No metrics entry: T-311 defines
        //    no counter, and the T-207 counters stay fill-ups/services.
        await _db.into(_db.syncQueueEntries).insert(
          SyncQueueEntriesCompanion.insert(
            ownerUid: ownerUid,
            entityType: _entityTypeDocument,
            entityId: document.id,
            parentPath: 'users/$ownerUid/bikes/$bikeId',
            operation: _operationCreate,
            syncStatus: _syncStatusPending,
            createdAt: now,
          ),
        );
      });
    });

    // The atomic write committed. Request a debounced drain here — OUTSIDE the
    // rider-write mutex and the transaction — so it fires only on success.
    // One drain request per create(), no matter how many queue entries the
    // write produced (T-201 D4, trigger 1).
    onSyncEnqueued?.call();
  }

  /// The ticket's single validation rule, plus presence/type guards.
  /// Runs BEFORE the transaction so failures write nothing.
  static void _validate(VehicleDocument document) {
    // Trimmed for the emptiness check alone: the stored value keeps
    // every character exactly as entered.
    if (document.number.trim().isEmpty) {
      throw const InvalidDocumentException(
        'Enter the document number exactly as printed.',
      );
    }
    if (!document.expiryDate.isAfter(document.issueDate)) {
      throw const InvalidDocumentException(
        'The expiry date must be after the issue date.',
      );
    }
    if (document.type == DocumentType.insurance &&
        (document.claimNumber == null ||
            document.claimNumber!.trim().isEmpty)) {
      throw const InvalidDocumentException(
        'Enter the insurance claim number exactly as printed.',
      );
    }
  }

  /// All local documents for a bike, nearest-expiry first. Local rows are
  /// the source of truth for display (offline-readable); pulled remote
  /// rows land in the same table.
  Future<List<VehicleDocument>> readByBike(String bikeId) async {
    final rows = await (_db.select(_db.riderDocuments)
          ..where((t) => t.bikeId.equals(bikeId))
          ..orderBy([(t) => OrderingTerm.asc(t.expiryDate)]))
        .get();
    return rows.map(_toDomain).whereType<VehicleDocument>().toList();
  }

  /// Live stream of a bike's local documents, nearest-expiry first.
  Stream<List<VehicleDocument>> watchByBike(String bikeId) {
    return (_db.select(_db.riderDocuments)
          ..where((t) => t.bikeId.equals(bikeId))
          ..orderBy([(t) => OrderingTerm.asc(t.expiryDate)]))
        .watch()
        .map((rows) => rows.map(_toDomain).whereType<VehicleDocument>().toList());
  }

  /// Maps one row, or null when its type is unknown to this app version.
  /// Forward-compatibility: a newer writer's type degrades to absence
  /// here, never to a crash that would break history reads.
  VehicleDocument? _toDomain(DocumentRow row) {
    final type = DocumentType.fromSlug(row.docType);
    if (type == null) return null;
    return VehicleDocument(
      id: row.id,
      type: type,
      number: row.docNumber,
      issueDate: row.issueDate,
      expiryDate: row.expiryDate,
      claimNumber: row.claimNumber,
      issuer: row.issuer,
      photoUrls: row.photoUrls.map((e) => e.toString()).toList(),
    );
  }
}
