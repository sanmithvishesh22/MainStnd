// T-203 — the Firestore composition edge for outbound sync.
//
// This is the ONLY sync file that touches Firebase. It translates a raw
// FirebaseException / client timeout into a typed [SyncFailure] and applies a
// client-side write deadline. SyncQueueProcessor stays Firebase-free (D1): it
// only ever catches [SyncFailure].
//
// Why the deadline exists (D5): the app runs Firestore with offline
// persistence disabled, so an unacknowledged `set()` never completes or
// throws — it hangs. Without a client deadline a queued write could hang
// forever and never surface as retryable. The deadline converts the hang into
// a retryable timeout [SyncFailure]; the deterministic document path is
// untouched, so retrying the same queue entry stays idempotent (T-201).

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'sync_failure.dart';
import 'sync_queue_processor.dart' show SyncWriter;

/// The client-side deadline for a single Firestore document write.
///
/// The smallest value that comfortably clears a healthy single-document write
/// on a slow mobile link, while sitting well inside the 30 s minimum retry
/// backoff (`_backoffDuration`) so a timed-out write is simply retried on the
/// next pass. Not a large arbitrary timeout (D5).
const Duration kFirestoreWriteDeadline = Duration(seconds: 10);

/// Translates a raw [FirebaseException] into a typed [SyncFailure] (D4).
///
/// permission-denied and invalid-argument are permanent; every other Firebase
/// code is retryable. The raw code + message is preserved in
/// [SyncFailure.detail] for the log and never reaches the rider-facing text.
SyncFailure syncFailureFromFirebaseException(FirebaseException e) {
  final detail = '${e.plugin}/${e.code}: ${e.message ?? ''}'.trim();
  switch (e.code) {
    case 'permission-denied':
      return SyncFailure(SyncFailureCode.permissionDenied, detail: detail);
    case 'invalid-argument':
      return SyncFailure(SyncFailureCode.invalidArgument, detail: detail);
    case 'unavailable':
      return SyncFailure(SyncFailureCode.unavailable, detail: detail);
    default:
      // Any other Firebase code (unauthenticated, aborted, deadline-exceeded,
      // resource-exhausted, cancelled, internal, failed-precondition, an
      // unknown code, …) is retryable (D4).
      return SyncFailure(SyncFailureCode.unknown, detail: detail);
  }
}

/// Wraps [inner] with the client [deadline] and typed-failure translation.
///
/// A timeout becomes a retryable timeout [SyncFailure]; a [FirebaseException]
/// is classified by [syncFailureFromFirebaseException]. Any other error is
/// left to the processor, which treats a non-[SyncFailure] as retryable (D1).
/// Injectable [deadline] so the edge is testable without a 10 s wait.
SyncWriter deadlineSyncWriter(
  SyncWriter inner, {
  Duration deadline = kFirestoreWriteDeadline,
}) {
  return (String path, Map<String, dynamic> data) async {
    try {
      await inner(path, data).timeout(deadline);
    } on TimeoutException catch (e) {
      throw SyncFailure(
        SyncFailureCode.timeout,
        detail: 'Firestore write exceeded ${deadline.inSeconds}s deadline: $e',
      );
    } on FirebaseException catch (e) {
      throw syncFailureFromFirebaseException(e);
    }
  };
}

/// The production [SyncWriter]: a Firestore `set()` at the deterministic
/// document path (idempotent retries), wrapped with the client deadline and
/// typed-failure translation. `FirebaseFirestore.instance` is read lazily,
/// inside the closure, so importing this file never touches Firebase.
final SyncWriter firestoreSyncWriter = deadlineSyncWriter(
  (String path, Map<String, dynamic> data) =>
      FirebaseFirestore.instance.doc(path).set(data),
);
