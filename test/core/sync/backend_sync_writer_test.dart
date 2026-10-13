// BackendSyncWriter tests (T-301 Slice 1, D301-B1..B5).
//
// The transport is a fake HttpPoster capturing the outgoing request; the
// token source is a stub function. No network, no Firebase.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/sync/backend_sync_writer.dart';
import 'package:mainstnd/core/sync/sync_failure.dart';
import 'package:mainstnd/core/sync/sync_idempotency.dart';

final _endpoint = Uri.parse('https://worker.example/sync/write');
const _token = 'test-id-token-abc123';

SyncQueueEntryRow _entry({int id = 7}) => SyncQueueEntryRow(
  id: id,
  ownerUid: 'uid-1',
  entityType: 'fill_up',
  entityId: 'fill-1',
  parentPath: 'users/uid-1/bikes/bike-1',
  operation: 'create',
  syncStatus: 'pending',
  retryCount: 0,
  createdAt: DateTime(2026, 9, 1),
);

const _payload = {'litres': 10.0, 'odometerKm': 5000};

BackendSyncWriter _writer({
  Future<String?> Function({bool forceRefresh})? tokens,
  required Future<http.Response> Function(http.BaseRequest) poster,
}) => BackendSyncWriter(
  config: BackendConfig(endpoint: _endpoint),
  tokenProvider: tokens ?? ({bool forceRefresh = false}) async => _token,
  poster: poster,
);

http.Response _ok({
  String updatedAt = '2026-09-17T04:04:17.207Z',
  String? key,
  bool duplicate = false,
  Map<String, String>? echo,
}) => http.Response(
  jsonEncode({
    'success': true,
    'entity': {'litres': 10.0},
    'updatedAt': updatedAt,
    // Default echoes the stable operation identity for the default
    // entry/payload (uid-1:fill_up:fill-1:create); callers with a
    // different entry pass the key explicitly.
    'idempotencyKey': key ?? _defaultKey,
    if (duplicate) 'duplicate': true,
    ...?echo,
  }),
  200,
);

/// Stable key for [_entry()] + [_payload] under the fixed scheme.
String get _defaultKey => idempotencyKeyFor(
  ownerUid: 'uid-1',
  entityType: 'fill_up',
  entityId: 'fill-1',
  operation: 'create',
  payload: Map<String, dynamic>.from(_payload),
);

void main() {
  group('envelope', () {
    test(
      'entityType/entityId/parentPath/operation/payload/stable-key',
      () async {
        http.BaseRequest? seen;
        final w = _writer(
          poster: (req) async {
            seen = req;
            return _ok();
          },
        );
        await w.writeEntry(entry: _entry(), path: 'p', payload: _payload);

        final req = seen!;
        expect(req.url, _endpoint);
        expect(req.headers['Authorization'], 'Bearer $_token');
        expect(req.headers['Content-Type'], 'application/json');
        expect(req.followRedirects, isFalse);
        final body =
            jsonDecode((req as http.Request).body) as Map<String, dynamic>;
        expect(body['entityType'], 'fill_up');
        expect(body['entityId'], 'fill-1');
        expect(body['parentPath'], 'users/uid-1/bikes/bike-1');
        expect(body['operation'], 'create');
        expect(body['payload'], _payload);
        // Stable operation identity — never the SQLite row id (reused
        // after reinstall): owner + type + stable entity UUID + operation.
        expect(body['idempotencyKey'], 'uid-1:fill_up:fill-1:create');
        expect(body['idempotencyKey'], isNot('7'));
      },
    );

    test('rider_metrics device updatedAt is stripped at the boundary',
        () async {
      http.BaseRequest? seen;
      final w = _writer(
        poster: (req) async {
          seen = req;
          final sent =
              jsonDecode((req as http.Request).body) as Map<String, dynamic>;
          return _ok(key: sent['idempotencyKey'] as String);
        },
      );
      final metrics = SyncQueueEntryRow(
        id: 9,
        ownerUid: 'uid-1',
        entityType: 'rider_metrics',
        entityId: 'uid-1',
        parentPath: 'users/uid-1',
        operation: 'create',
        syncStatus: 'pending',
        retryCount: 0,
        createdAt: DateTime(2026, 9, 1),
      );
      await w.writeEntry(
        entry: metrics,
        path: 'p',
        payload: {'fillUpsLogged': 3, 'updatedAt': DateTime(2026, 9, 1)},
      );

      final body =
          jsonDecode((seen! as http.Request).body) as Map<String, dynamic>;
      final payload = body['payload'] as Map<String, dynamic>;
      // Backend denylist rejects client updatedAt (D301-B3); it stamps its
      // own. The shared rebuild keeps the field for the direct path.
      expect(payload.containsKey('updatedAt'), isFalse);
      expect(payload['fillUpsLogged'], 3);
    });
  });

  group('response', () {
    test('success parses authoritative updatedAt', () async {
      final w = _writer(poster: (_) async => _ok());
      final out = await w.writeEntry(
        entry: _entry(),
        path: 'p',
        payload: _payload,
      );
      expect(
        out.authoritativeUpdatedAt,
        DateTime.parse('2026-09-17T04:04:17.207Z'),
      );
      expect(out.duplicate, isFalse);
    });

    test('missing updatedAt is terminal', () async {
      final w = _writer(
        poster: (_) async => http.Response(
          jsonEncode({
            'success': true,
            'entity': {},
            'idempotencyKey': _defaultKey,
          }),
          200,
        ),
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
    });

    test('mismatched idempotencyKey is terminal', () async {
      final w = _writer(poster: (_) async => _ok(key: '999'));
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
    });

    test('malformed JSON is terminal', () async {
      final w = _writer(poster: (_) async => http.Response('not-json{', 200));
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
    });
  });

  group('failures', () {
    test('network error is retryable and token-free', () async {
      final w = _writer(poster: (_) => throw const SocketExceptionClosed());
      try {
        await w.writeEntry(entry: _entry(), path: 'p', payload: _payload);
        fail('expected SyncFailure');
      } on SyncFailure catch (e) {
        expect(e.isPermanent, isFalse);
        expect(e.toString(), isNot(contains(_token)));
      }
    });

    test('timeout is retryable', () async {
      final w = _writer(poster: (_) => Completer<http.Response>().future);
      // Shorten via config copy for speed.
      final fast = BackendSyncWriter(
        config: BackendConfig(
          endpoint: _endpoint,
          timeout: const Duration(milliseconds: 50),
        ),
        tokenProvider: ({bool forceRefresh = false}) async => _token,
        poster: (_) => Completer<http.Response>().future,
      );
      expect(w.config.timeout, const Duration(seconds: 10));
      await expectLater(
        fast.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.timeout,
          ),
        ),
      );
    });

    test('429 and 5xx are retryable', () async {
      for (final status in [429, 500, 503]) {
        final w = _writer(poster: (_) async => http.Response('x', status));
        try {
          await w.writeEntry(entry: _entry(), path: 'p', payload: _payload);
          fail('expected SyncFailure for $status');
        } on SyncFailure catch (e) {
          expect(e.isPermanent, isFalse, reason: '$status');
        }
      }
    });

    test(
      '400 is terminal invalidArgument; 403 terminal permissionDenied',
      () async {
        var w = _writer(poster: (_) async => http.Response('x', 400));
        await expectLater(
          w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
          throwsA(
            isA<SyncFailure>().having(
              (e) => e.code,
              'code',
              SyncFailureCode.invalidArgument,
            ),
          ),
        );
        w = _writer(poster: (_) async => http.Response('x', 403));
        await expectLater(
          w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
          throwsA(
            isA<SyncFailure>().having(
              (e) => e.code,
              'code',
              SyncFailureCode.permissionDenied,
            ),
          ),
        );
      },
    );

    test('first 401 refreshes once and retries', () async {
      var calls = 0;
      var refreshed = false;
      final w = BackendSyncWriter(
        config: BackendConfig(endpoint: _endpoint),
        tokenProvider: ({bool forceRefresh = false}) async {
          calls++;
          if (forceRefresh) refreshed = true;
          return _token;
        },
        poster: (_) async =>
            calls > 1 ? _ok() : http.Response('unauthorized', 401),
      );
      final out = await w.writeEntry(
        entry: _entry(),
        path: 'p',
        payload: _payload,
      );
      expect(refreshed, isTrue);
      expect(calls, 2);
      expect(out.authoritativeUpdatedAt, isNotNull);
    });

    test('second 401 is terminal', () async {
      var calls = 0;
      final w = BackendSyncWriter(
        config: BackendConfig(endpoint: _endpoint),
        tokenProvider: ({bool forceRefresh = false}) async {
          calls++;
          return _token;
        },
        poster: (_) async => http.Response('unauthorized', 401),
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.permissionDenied,
          ),
        ),
      );
      expect(calls, 2, reason: 'exactly one refresh, no loop');
    });

    test(
      'typed SyncFailure from transport passes through unmodified',
      () async {
        // A poster that already throws the typed contract must not be
        // downgraded to unknown/retryable by the catch-all.
        const typed = SyncFailure(
          SyncFailureCode.permissionDenied,
          detail: 'second 401',
        );
        final w = _writer(poster: (_) => throw typed);
        try {
          await w.writeEntry(entry: _entry(), path: 'p', payload: _payload);
          fail('expected SyncFailure');
        } on SyncFailure catch (e) {
          expect(e.code, SyncFailureCode.permissionDenied);
          expect(e.isPermanent, isTrue);
        }
      },
    );

    test('null token is terminal without HTTP call', () async {
      var posted = false;
      final w = BackendSyncWriter(
        config: BackendConfig(endpoint: _endpoint),
        tokenProvider: ({bool forceRefresh = false}) async => null,
        poster: (req) async {
          posted = true;
          return _ok();
        },
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(isA<SyncFailure>()),
      );
      expect(posted, isFalse);
    });
  });

  group('security', () {
    test('redirect responses are terminal, redirects disabled', () async {
      http.BaseRequest? seen;
      final w = _writer(
        poster: (req) async {
          seen = req;
          return http.Response(
            '',
            301,
            headers: {'location': 'https://evil/x'},
          );
        },
      );
      expect(seen, isNull);
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
      expect(seen!.followRedirects, isFalse);
    });

    test('oversized response is terminal', () async {
      final w = BackendSyncWriter(
        config: BackendConfig(endpoint: _endpoint, maxBodyBytes: 10),
        tokenProvider: ({bool forceRefresh = false}) async => _token,
        poster: (_) async => _ok(),
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(isA<SyncFailure>()),
      );
    });
  });

  group('timestamp serialization (5 Oct -> 6 Oct regression)', () {
    Future<String> sentTimestamp(Map<String, dynamic> payload) async {
      http.BaseRequest? seen;
      final w = _writer(
        poster: (req) async {
          seen = req;
          final sent =
              jsonDecode((req as http.Request).body) as Map<String, dynamic>;
          return _ok(key: sent['idempotencyKey'] as String);
        },
      );
      await w.writeEntry(entry: _entry(), path: 'p', payload: payload);
      final body =
          jsonDecode((seen! as http.Request).body) as Map<String, dynamic>;
      return (body['payload'] as Map<String, dynamic>)['timestamp'] as String;
    }

    test('local DateTime is emitted as UTC with a zone designator', () async {
      // 5 Oct 20:35 local: the exact wall time that displayed as 6/10/2026
      // after a zone-lossy round trip (offset-less ISO parsed as UTC).
      final local = DateTime(2026, 10, 5, 20, 35, 12);
      final sent = await sentTimestamp({'timestamp': local});

      // Unambiguous: always UTC with a trailing Z, never offset-less.
      expect(sent, endsWith('Z'));
      expect(sent, local.toUtc().toIso8601String());
      // Same instant: parsing the sent string recovers the original.
      expect(DateTime.parse(sent).toUtc(), local.toUtc());
    });

    test('calendar date survives the transport for 4/5/6 Oct', () async {
      for (final day in [4, 5, 6]) {
        final local = DateTime(2026, 10, day, 20, 35, 12);
        final sent = await sentTimestamp({'timestamp': local});
        final back = DateTime.parse(sent).toLocal();
        expect(
          (back.year, back.month, back.day),
          (local.year, local.month, local.day),
          reason: 'day $day Oct must not shift',
        );
      }
    });

    test('midnight-boundary times keep their calendar day', () async {
      // 00:30 local: a UTC-normalized instant that must still read back
      // on the same local calendar date (not the previous UTC day).
      final local = DateTime(2026, 10, 5, 0, 30);
      final sent = await sentTimestamp({'timestamp': local});
      final back = DateTime.parse(sent).toLocal();
      expect((back.year, back.month, back.day), (2026, 10, 5));
    });

    test('nested timestamps are converted too', () async {
      http.BaseRequest? seen;
      final w = _writer(
        poster: (req) async {
          seen = req;
          final sent =
              jsonDecode((req as http.Request).body) as Map<String, dynamic>;
          return _ok(key: sent['idempotencyKey'] as String);
        },
      );
      final at = DateTime(2026, 10, 5, 12);
      await w.writeEntry(
        entry: _entry(),
        path: 'p',
        payload: {
          'timestamp': at,
          'meta': {
            'at': at,
            'list': [at],
          },
        },
      );
      final body =
          jsonDecode((seen! as http.Request).body) as Map<String, dynamic>;
      final payload = body['payload'] as Map<String, dynamic>;
      expect(payload['timestamp'], at.toUtc().toIso8601String());
      expect(
        (payload['meta'] as Map<String, dynamic>)['at'],
        at.toUtc().toIso8601String(),
      );
      expect(
        ((payload['meta'] as Map<String, dynamic>)['list'] as List).single,
        at.toUtc().toIso8601String(),
      );
    });
  });

  group('operation-identity acknowledgement', () {
    Map<String, String> echoFor(SyncQueueEntryRow e) => {
      'entityType': e.entityType,
      'entityId': e.entityId,
      'operation': e.operation,
    };

    test('matching identity echo is acknowledged', () async {
      final w = _writer(poster: (_) async => _ok(echo: echoFor(_entry())));
      final out = await w.writeEntry(
        entry: _entry(),
        path: 'p',
        payload: _payload,
      );
      expect(out.authoritativeUpdatedAt, isNotNull);
      expect(out.duplicate, isFalse);
    });

    test('verified replay (duplicate:true) is acknowledged', () async {
      final w = _writer(
        poster: (_) async => _ok(duplicate: true, echo: echoFor(_entry())),
      );
      final out = await w.writeEntry(
        entry: _entry(),
        path: 'p',
        payload: _payload,
      );
      expect(out.duplicate, isTrue);
    });

    test('echo absent (pre-fix Worker) is still accepted', () async {
      final w = _writer(poster: (_) async => _ok());
      final out = await w.writeEntry(
        entry: _entry(),
        path: 'p',
        payload: _payload,
      );
      expect(out.authoritativeUpdatedAt, isNotNull);
    });

    test('mismatched entityId echo is terminal (never acknowledge)', () async {
      final w = _writer(
        poster: (_) async => _ok(
          echo: {
            'entityType': 'fill_up',
            'entityId': 'other-id',
            'operation': 'create',
          },
        ),
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
    });

    test('mismatched operation echo is terminal', () async {
      final w = _writer(
        poster: (_) async => _ok(
          echo: {
            'entityType': 'fill_up',
            'entityId': 'fill-1',
            'operation': 'update',
          },
        ),
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
    });

    test('409 conflict is terminal and token-free', () async {
      final w = _writer(
        poster: (_) async => http.Response(
          jsonEncode({
            'success': false,
            'error': {'code': 'CONFLICT', 'message': 'taken'},
          }),
          409,
        ),
      );
      try {
        await w.writeEntry(entry: _entry(), path: 'p', payload: _payload);
        fail('expected SyncFailure');
      } on SyncFailure catch (e) {
        expect(e.isPermanent, isTrue);
        expect(e.code, SyncFailureCode.invalidArgument);
        expect(e.toString(), isNot(contains(_token)));
      }
    });

    test('success:false with 200 is terminal (ambiguous outcome)', () async {
      final w = _writer(
        poster: (_) async => http.Response(jsonEncode({'success': false}), 200),
      );
      await expectLater(
        w.writeEntry(entry: _entry(), path: 'p', payload: _payload),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.code,
            'code',
            SyncFailureCode.invalidArgument,
          ),
        ),
      );
    });
  });

  group('stable keys across installations', () {
    test('key ignores the SQLite row id', () async {
      http.BaseRequest? seen;
      final w = _writer(
        poster: (req) async {
          seen = req;
          final sent =
              jsonDecode((req as http.Request).body) as Map<String, dynamic>;
          return _ok(key: sent['idempotencyKey'] as String);
        },
      );
      // Same logical operation, fresh database with a different row id.
      await w.writeEntry(entry: _entry(id: 1), path: 'p', payload: _payload);
      final body =
          jsonDecode((seen! as http.Request).body) as Map<String, dynamic>;
      expect(body['idempotencyKey'], 'uid-1:fill_up:fill-1:create');
    });

    test('different UIDs never share a key', () async {
      Future<String> sendKey(String owner) async {
        http.BaseRequest? seen;
        final w = _writer(
          poster: (req) async {
            seen = req;
            final sent =
                jsonDecode((req as http.Request).body) as Map<String, dynamic>;
            return _ok(key: sent['idempotencyKey'] as String);
          },
        );
        final e = SyncQueueEntryRow(
          id: 7,
          ownerUid: owner,
          entityType: 'fill_up',
          entityId: 'fill-1',
          parentPath: 'users/$owner/bikes/bike-1',
          operation: 'create',
          syncStatus: 'pending',
          retryCount: 0,
          createdAt: DateTime(2026, 9, 1),
        );
        await w.writeEntry(entry: e, path: 'p', payload: _payload);
        return (jsonDecode((seen! as http.Request).body)
                as Map<String, dynamic>)['idempotencyKey']
            as String;
      }

      final a = await sendKey('uid-1');
      final b = await sendKey('uid-2');
      expect(a, isNot(b));
    });

    test(
      'metrics: identical retry shares a key, new counters get a new key',
      () async {
        Future<String> sendKey(Map<String, dynamic> payload) async {
          http.BaseRequest? seen;
          final w = _writer(
            poster: (req) async {
              seen = req;
              final sent =
                  jsonDecode((req as http.Request).body)
                      as Map<String, dynamic>;
              return _ok(key: sent['idempotencyKey'] as String);
            },
          );
          final metrics = SyncQueueEntryRow(
            id: 9,
            ownerUid: 'uid-1',
            entityType: 'rider_metrics',
            entityId: 'uid-1',
            parentPath: 'users/uid-1',
            operation: 'create',
            syncStatus: 'pending',
            retryCount: 0,
            createdAt: DateTime(2026, 9, 1),
          );
          await w.writeEntry(entry: metrics, path: 'p', payload: payload);
          return (jsonDecode((seen! as http.Request).body)
                  as Map<String, dynamic>)['idempotencyKey']
              as String;
        }

        final k1 = await sendKey({'fillUpsLogged': 3, 'servicesLogged': 1});
        final k2 = await sendKey({'fillUpsLogged': 3, 'servicesLogged': 1});
        final k3 = await sendKey({'fillUpsLogged': 4, 'servicesLogged': 1});
        // Same logical state retried: deduplicates (verified replay).
        expect(k2, k1);
        // New counter state: a new logical operation, writes through.
        expect(k3, isNot(k1));
        for (final k in [k1, k2, k3]) {
          expect(k, startsWith('uid-1:rider_metrics:uid-1:create:'));
        }
      },
    );
  });
}

class SocketExceptionClosed implements Exception {
  const SocketExceptionClosed();
  @override
  String toString() => 'SocketException: Connection closed (test)';
}
