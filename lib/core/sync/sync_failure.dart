// T-203 — typed sync-failure classification.
//
// Standalone by design: NO Drift import, NO Firebase import. The Firestore
// composition edge (firestore_sync_writer.dart) translates a raw
// FirebaseException / timeout into one of these; SyncQueueProcessor consumes
// SyncFailure and never sees a FirebaseException. app_database.dart imports
// only [SyncFailureCode] (for the textEnum column), so this file must stay
// dependency-free to avoid an import cycle.
//
// D1/D4: exactly two codes are permanent — permission-denied and
// invalid-argument. Everything else (network, timeout, unavailable, an
// unrecognised Firebase code, or a non-SyncFailure exception) is retryable.
// Permanence is a property of the typed code, never derived by matching the
// stored reason string (D1).

/// The typed failure classification persisted on a terminally-failed queue row
/// (`SyncQueueEntries.failureCode`, stored as the enum's `.name` via textEnum).
///
/// Persisted constants must never be renamed or removed once introduced (D2):
/// textEnum stores the name, so a rename would orphan existing rows.
enum SyncFailureCode {
  /// Firestore `permission-denied`. Permanent: the security rules will never
  /// accept this write, so retrying forever would leave a row that looks
  /// synced and is not.
  permissionDenied,

  /// Firestore `invalid-argument`. Permanent: the document shape is rejected
  /// by the server; retrying the same payload cannot succeed.
  invalidArgument,

  /// The write did not reach the server, or the server was momentarily
  /// unavailable. Retryable.
  unavailable,

  /// The client-side deadline elapsed before the write was acknowledged
  /// (D5 — an offline `set()` hangs rather than throwing when Firestore
  /// persistence is disabled). Retryable.
  timeout,

  /// An unrecognised Firebase code, or any non-SyncFailure exception.
  /// Retryable by default (D4).
  unknown;

  /// True only for the two codes T-203 defines as permanent (D4). Retrying a
  /// permanent failure is pointless; it must move the row to a terminal state.
  bool get isPermanent =>
      this == SyncFailureCode.permissionDenied ||
      this == SyncFailureCode.invalidArgument;
}

/// A classified sync failure.
///
/// Carries three separable things the ticket requires:
/// - a typed [code] (permanence is read from it, not from string matching),
/// - a [riderMessage] safe to show a rider — never contains raw error text,
/// - an optional [detail] holding the raw error for the log / `errorReason`.
class SyncFailure implements Exception {
  const SyncFailure(this.code, {this.detail});

  /// Retryable failure from an unclassified error (a non-SyncFailure exception
  /// reaching the processor). Defaults to [SyncFailureCode.unknown] so an
  /// unexpected error is retried, never treated as a permanent rejection (D1).
  factory SyncFailure.fromUnclassified(Object error) =>
      SyncFailure(SyncFailureCode.unknown, detail: error.toString());

  /// The typed classification. Source of truth for permanence.
  final SyncFailureCode code;

  /// Raw diagnostic text (Firebase code + message, or an exception's
  /// `toString()`). For the log and the `errorReason` column only. Null when
  /// there was no underlying detail to preserve.
  final String? detail;

  /// True when this failure must move the row to the terminal `failed` state.
  bool get isPermanent => code.isPermanent;

  /// Text safe to surface to a rider. Deliberately generic and free of any
  /// raw exception / Firebase text (T-203: "the rider-facing message must not
  /// contain it"). The [detail] is never interpolated here.
  String get riderMessage {
    switch (code) {
      case SyncFailureCode.permissionDenied:
      case SyncFailureCode.invalidArgument:
        return "This entry couldn't be saved to the cloud and won't be "
            'retried. It is still safe on this device.';
      case SyncFailureCode.unavailable:
      case SyncFailureCode.timeout:
      case SyncFailureCode.unknown:
        return "This entry hasn't synced yet. We'll keep trying.";
    }
  }

  /// The full log line: the code and the raw [detail]. This is what the
  /// processor stores in `errorReason` and what a log sink would print — it
  /// intentionally DOES carry the raw error, which [riderMessage] does not.
  String get logRepresentation =>
      'SyncFailure(${code.name})${detail == null ? '' : ': $detail'}';

  @override
  String toString() => logRepresentation;
}

/// Session-revoked authentication failure (T-303 Slice 1, D1/D8).
///
/// Thrown ONLY for the two session-terminal cases the backend edge can
/// prove: a second 401 after the single forced refresh, and a null/empty
/// token during a signed-in drain. Carries the exact T-301 contract —
/// same [SyncFailureCode.permissionDenied] code, same detail strings, same
/// `isPermanent` — so every existing consumer that catches [SyncFailure]
/// behaves identically; the subtype only adds type precision for the
/// owner-drain halt interpreter, which intercepts it before the terminal
/// failure path. Genuine denials (403, 400, malformed) keep throwing plain
/// [SyncFailure] and are unaffected.
///
/// [source] names which proof armed it (T-303 Slice 2, D2): the durable
/// halt marker records it, so recovery can distinguish the two arming
/// paths without parsing detail strings.
class SessionRevokedFailure extends SyncFailure {
  const SessionRevokedFailure({super.detail, required this.source})
    : super(SyncFailureCode.permissionDenied);

  final AuthRevokeSource source;
}

/// Which session-terminal proof produced a [SessionRevokedFailure].
enum AuthRevokeSource {
  /// Second 401 after the single forced refresh.
  second401,

  /// Null/empty token during a signed-in drain.
  nullSession,
}
