// T-203 — SyncFailure classification tests (D1/D4).
//
// Pure model: no Drift, no Firebase, no database. These lock the three
// separable properties the ticket requires — typed permanence, a rider-safe
// message that never leaks raw error text, and a log line that does.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';

void main() {
  test('only permission-denied and invalid-argument are permanent (D4)', () {
    expect(SyncFailureCode.permissionDenied.isPermanent, isTrue);
    expect(SyncFailureCode.invalidArgument.isPermanent, isTrue);
    expect(SyncFailureCode.unavailable.isPermanent, isFalse);
    expect(SyncFailureCode.timeout.isPermanent, isFalse);
    expect(SyncFailureCode.unknown.isPermanent, isFalse);
  });

  test('SyncFailure.isPermanent reads straight from the typed code', () {
    expect(
      const SyncFailure(SyncFailureCode.permissionDenied).isPermanent,
      isTrue,
    );
    expect(
      const SyncFailure(SyncFailureCode.unavailable).isPermanent,
      isFalse,
    );
  });

  test('logRepresentation carries both the code name and the raw detail', () {
    const f = SyncFailure(
      SyncFailureCode.permissionDenied,
      detail: 'cloud_firestore/permission-denied: Missing or insufficient '
          'permissions',
    );
    expect(f.logRepresentation, contains('permissionDenied'));
    expect(f.logRepresentation, contains('Missing or insufficient permissions'));
    // toString() is the same log line (what a log sink prints).
    expect(f.toString(), f.logRepresentation);
  });

  test('riderMessage never leaks the raw detail or Firebase code', () {
    const secret = 'permission-denied: rules line 42 rejected uid xyz';
    const f = SyncFailure(SyncFailureCode.permissionDenied, detail: secret);
    expect(f.riderMessage, isNot(contains(secret)));
    expect(f.riderMessage, isNot(contains('permission-denied')));
  });

  test('permanent and retryable failures give the rider distinct guidance', () {
    const permanent = SyncFailure(SyncFailureCode.invalidArgument);
    const retryable = SyncFailure(SyncFailureCode.unavailable);
    expect(permanent.riderMessage, isNot(equals(retryable.riderMessage)));
    // The retryable message reassures; the permanent one does not promise a retry.
    expect(retryable.riderMessage.toLowerCase(), contains('keep trying'));
    expect(permanent.riderMessage.toLowerCase(), isNot(contains('keep trying')));
  });

  test('fromUnclassified is a retryable unknown carrying the error text', () {
    final f = SyncFailure.fromUnclassified(StateError('boom'));
    expect(f.code, SyncFailureCode.unknown);
    expect(f.isPermanent, isFalse);
    expect(f.detail, contains('boom'));
  });
}
