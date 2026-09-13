// T-203 — Firestore composition-edge tests (D5/D4).
//
// Covers the two things the edge owns: the client write deadline (a hang
// becomes a retryable timeout SyncFailure) and the FirebaseException →
// SyncFailure translation table. No Firebase.initializeApp: FirebaseException
// is a plain constructible value and the deadline wrapper takes an injected
// inner writer, so nothing here touches FirebaseFirestore.instance.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/sync/firestore_sync_writer.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
// SyncWriter is declared in sync_queue_processor.dart; firestore_sync_writer.dart
// imports it with `show` and re-exports nothing, so the test needs it directly.
import 'package:mainstnd/core/sync/sync_queue_processor.dart' show SyncWriter;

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

  // T-201 — the server-timestamp decorator (D1/D3). A recording inner captures
  // exactly what the decorator forwards, so the sentinel is proven at the writer
  // layer with no live Firebase (FieldValue.serverTimestamp() is a plain
  // sentinel value, like FirebaseException above).
  group('serverStampedWriter (T-201 D1/D3)', () {
    ({String path, Map<String, dynamic> data})? seen;
    SyncWriter recorder() => (path, data) async => seen = (path: path, data: data);

    setUp(() => seen = null);

    test('1. adds a syncedAt field to the payload delivered to the inner writer',
        () async {
      await serverStampedWriter(recorder())('p', const {'litres': 12.0});
      expect(seen!.data.containsKey('syncedAt'), isTrue);
    });

    test('2. the syncedAt value is a Firestore server sentinel, not a client clock',
        () async {
      await serverStampedWriter(recorder())('p', const {});
      expect(seen!.data['syncedAt'], isA<FieldValue>());
    });

    test('3. preserves the caller fields and path unchanged alongside the stamp',
        () async {
      await serverStampedWriter(recorder())(
        'users/u/bikes/b/fillUps/x',
        const {'litres': 12.0, 'odometerKm': 6000, 'isFullTank': true},
      );
      expect(seen!.path, 'users/u/bikes/b/fillUps/x');
      expect(seen!.data['litres'], 12.0);
      expect(seen!.data['odometerKm'], 6000);
      expect(seen!.data['isFullTank'], true);
    });

    test('4. leaves device timestamps intact — syncedAt is an independent server '
        'field (T-201 D1)', () async {
      final t = DateTime(2026, 9, 9, 10);
      await serverStampedWriter(recorder())('p', {'timestamp': t, 'updatedAt': t});
      expect(seen!.data['timestamp'], t); // device event time untouched
      expect(seen!.data['updatedAt'], t); // device row time untouched
      expect(seen!.data['syncedAt'], isA<FieldValue>()); // server time added
    });

    test('5. does not mutate the caller\'s map', () async {
      final original = <String, dynamic>{'litres': 12.0};
      await serverStampedWriter(recorder())('p', original);
      expect(original.containsKey('syncedAt'), isFalse);
    });

    test('6. composed outside the deadline: the deadline still wraps the stamped '
        'write (T-201 D3)', () async {
      // A fast stamped write succeeds and still carries the sentinel...
      await serverStampedWriter(
        deadlineSyncWriter(recorder(), deadline: const Duration(seconds: 5)),
      )('p', const {'litres': 1.0});
      expect(seen!.data['syncedAt'], isA<FieldValue>());
      expect(seen!.data['litres'], 1.0);

      // ...and a hanging inner still times out as a retryable SyncFailure,
      // proving the deadline wraps the (stamped) network call.
      final hangs = serverStampedWriter(
        deadlineSyncWriter(
          (_, _) => Completer<void>().future,
          deadline: const Duration(milliseconds: 20),
        ),
      );
      await expectLater(
        () => hangs('p', const {}),
        throwsA(isA<SyncFailure>()
            .having((f) => f.code, 'code', SyncFailureCode.timeout)),
      );
    });
  });
}
