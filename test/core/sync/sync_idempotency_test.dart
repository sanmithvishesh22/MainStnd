// Stable idempotency identities: derivation, namespaces, and metrics
// deduplication semantics. No network, no database — pure key function.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/sync/sync_idempotency.dart';

void main() {
  group('identity keys', () {
    test('fill_up key embeds owner, type, entity UUID, and operation', () {
      expect(
        idempotencyKeyFor(
          ownerUid: 'uid-1',
          entityType: 'fill_up',
          entityId: 'some-uuid-4',
          operation: 'create',
        ),
        'uid-1:fill_up:some-uuid-4:create',
      );
    });

    test('all supported entity types derive distinct keys', () {
      final keys = {
        for (final t in [
          'fill_up',
          'service_record',
          'document',
          'ride',
          'rider_metrics',
        ])
          t: idempotencyKeyFor(
            ownerUid: 'uid-1',
            entityType: t,
            entityId: 'entity-1',
            operation: 'create',
            payload: const {'fillUpsLogged': 1},
          ),
      };
      expect(keys.values.toSet(), hasLength(keys.length));
    });

    test('create vs update for one entity are distinct operations', () {
      final create = idempotencyKeyFor(
        ownerUid: 'uid-1',
        entityType: 'fill_up',
        entityId: 'e-1',
        operation: 'create',
      );
      final update = idempotencyKeyFor(
        ownerUid: 'uid-1',
        entityType: 'fill_up',
        entityId: 'e-1',
        operation: 'update',
      );
      expect(create, isNot(update));
    });

    test('key is a single Firestore-safe path segment', () {
      final key = idempotencyKeyFor(
        ownerUid: 'uid-1',
        entityType: 'service_record',
        entityId: 'e-1',
        operation: 'create',
      );
      expect(key, isNot(contains('/')));
      expect(key, isNot(contains(r'\')));
      expect(key.isNotEmpty, isTrue);
    });

    test('retries of the same queue row are stable', () {
      String key() => idempotencyKeyFor(
        ownerUid: 'uid-1',
        entityType: 'document',
        entityId: 'doc-uuid',
        operation: 'create',
      );
      expect(key(), key());
    });
  });

  group('cross-installation isolation', () {
    test('reused SQLite ids cannot collide: keys never look like integers', () {
      for (final type in ['fill_up', 'service_record', 'document', 'ride']) {
        final key = idempotencyKeyFor(
          ownerUid: 'uid-1',
          entityType: type,
          entityId: 'fresh-uuid-after-reinstall',
          operation: 'create',
        );
        expect(isLegacyIntegerIdempotencyKey(key), isFalse);
      }
    });

    test('two UIDs with the same local integer history never match', () {
      final a = idempotencyKeyFor(
        ownerUid: 'uid-1',
        entityType: 'fill_up',
        entityId: 'shared-uuid-shape',
        operation: 'create',
      );
      final b = idempotencyKeyFor(
        ownerUid: 'uid-2',
        entityType: 'fill_up',
        entityId: 'shared-uuid-shape',
        operation: 'create',
      );
      expect(a, isNot(b));
    });

    test('legacy detector only matches bare integers', () {
      expect(isLegacyIntegerIdempotencyKey('7'), isTrue);
      expect(isLegacyIntegerIdempotencyKey('007'), isTrue);
      expect(isLegacyIntegerIdempotencyKey('uid-1:fill_up:e:create'), isFalse);
      expect(isLegacyIntegerIdempotencyKey('key-fill_up-1'), isFalse);
      expect(isLegacyIntegerIdempotencyKey(''), isFalse);
    });
  });

  group('rider_metrics deduplication semantics', () {
    // Documented contract (see sync_idempotency.dart): coalesced metrics
    // generations with identical counter state deduplicate (verified
    // replay); any new counter state is a new logical operation with a
    // new key and must write through.
    const base = {
      'ownerUid': 'uid-1',
      'entityType': 'rider_metrics',
      'entityId': 'uid-1',
      'operation': 'create',
    };

    String metricsKey(Map<String, dynamic> payload) => idempotencyKeyFor(
      ownerUid: base['ownerUid']!,
      entityType: base['entityType']!,
      entityId: base['entityId']!,
      operation: base['operation']!,
      payload: payload,
    );

    test('identical counter state retried shares one key', () {
      expect(
        metricsKey({'fillUpsLogged': 3, 'servicesLogged': 1}),
        metricsKey({'fillUpsLogged': 3, 'servicesLogged': 1}),
      );
    });

    test('field order does not affect the key', () {
      expect(
        metricsKey({'fillUpsLogged': 3, 'servicesLogged': 1}),
        metricsKey({'servicesLogged': 1, 'fillUpsLogged': 3}),
      );
    });

    test('any counter change is a new logical operation', () {
      final before = metricsKey({'fillUpsLogged': 3, 'servicesLogged': 1});
      expect(
        metricsKey({'fillUpsLogged': 4, 'servicesLogged': 1}),
        isNot(before),
      );
      expect(
        metricsKey({'fillUpsLogged': 3, 'servicesLogged': 2}),
        isNot(before),
      );
    });

    test('metrics keys never collide with the legacy integer namespace', () {
      expect(
        isLegacyIntegerIdempotencyKey(
          metricsKey({'fillUpsLogged': 1, 'servicesLogged': 0}),
        ),
        isFalse,
      );
    });
  });
}
