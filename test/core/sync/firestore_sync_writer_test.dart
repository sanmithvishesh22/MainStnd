// T-203 — Firestore composition-edge tests (D5/D4).
//
// Covers the two things the edge owns: the client write deadline (a hang
// becomes a retryable timeout SyncFailure) and the FirebaseException →
// SyncFailure translation table. No Firebase.initializeApp: FirebaseException
// is a plain constructible value and the deadline wrapper takes an injected
// inner writer, so nothing here touches FirebaseFirestore.instance.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/sync/firestore_sync_writer.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';

void main() {
  group('deadlineSyncWriter', () {
    test('a write that exceeds the deadline becomes a retryable timeout', () async {
      // Inner writer never completes -> the injected short deadline fires.
      final writer = deadlineSyncWriter(
        (_, _) => Completer<void>().future,
        deadline: const Duration(milliseconds: 20),
      );

      await expectLater(
        () => writer('users/u/bikes/b/fillUps/x', const {}),
        throwsA(
          isA<SyncFailure>()
              .having((f) => f.code, 'code', SyncFailureCode.timeout)
              .having((f) => f.isPermanent, 'isPermanent', isFalse),
        ),
      );
    });

    test('a fast write inside the deadline just succeeds', () async {
      var called = false;
      final writer = deadlineSyncWriter(
        (_, _) async => called = true,
        deadline: const Duration(seconds: 5),
      );
      await writer('p', const {});
      expect(called, isTrue);
    });

    test('a FirebaseException from the inner write is translated to SyncFailure',
        () async {
      final writer = deadlineSyncWriter(
        (_, _) async => throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        ),
        deadline: const Duration(seconds: 5),
      );

      await expectLater(
        () => writer('p', const {}),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.code,
            'code',
            SyncFailureCode.permissionDenied,
          ),
        ),
      );
    });
  });

  group('syncFailureFromFirebaseException', () {
    FirebaseException fe(String code) =>
        FirebaseException(plugin: 'cloud_firestore', code: code, message: 'm');

    test('permission-denied and invalid-argument map to permanent codes', () {
      expect(
        syncFailureFromFirebaseException(fe('permission-denied')).code,
        SyncFailureCode.permissionDenied,
      );
      expect(
        syncFailureFromFirebaseException(fe('invalid-argument')).code,
        SyncFailureCode.invalidArgument,
      );
      expect(
        syncFailureFromFirebaseException(fe('permission-denied')).isPermanent,
        isTrue,
      );
      expect(
        syncFailureFromFirebaseException(fe('invalid-argument')).isPermanent,
        isTrue,
      );
    });

    test('unavailable maps to the retryable unavailable code', () {
      final f = syncFailureFromFirebaseException(fe('unavailable'));
      expect(f.code, SyncFailureCode.unavailable);
      expect(f.isPermanent, isFalse);
    });

    test('any other Firebase code is retryable unknown (D4)', () {
      for (final code in const [
        'unauthenticated',
        'deadline-exceeded',
        'resource-exhausted',
        'aborted',
        'cancelled',
        'internal',
        'failed-precondition',
        'some-brand-new-code',
      ]) {
        final f = syncFailureFromFirebaseException(fe(code));
        expect(f.code, SyncFailureCode.unknown, reason: code);
        expect(f.isPermanent, isFalse, reason: code);
      }
    });

    test('the raw code and message are preserved in detail for the log', () {
      final f = syncFailureFromFirebaseException(fe('permission-denied'));
      expect(f.detail, contains('permission-denied'));
      expect(f.detail, contains('cloud_firestore'));
    });
  });
}
