// T-103 — the typed failure for a malformed reference document.
//
// Every member is read off the typed object; nothing here matches the message
// text, which is the whole point of the ticket's third criterion.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/maintenance/domain/maintenance_failure.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';

/// The shape service_interval_rules_repository.dart:43 hands fromMap, with the
/// tier under test dropped in. One schedule entry is enough — the ascending
/// sort is the repository test's business, not this file's.
///
/// `source` and `lastVerified` default to valid values so the six tier cases
/// below stay about the tier; the T-112 cases pass their own.
Map<String, dynamic> ruleMap(
  Object? costTier, {
  Object? source = const <String, dynamic>{
    'sourceUrl': 'https://www.ktm.com/en-in',
    'sourceTitle': "KTM 390 Duke Owner's Manual",
  },
  Object? lastVerified = '2026-08-17',
  List<dynamic>? serviceSchedule,
}) => <String, dynamic>{
  'costTier': costTier,
  'source': source,
  'lastVerified': lastVerified,
  'serviceSchedule':
      serviceSchedule ??
      const <dynamic>[
        <String, dynamic>{
          'serviceNumber': 1,
          'serviceLabel': '1st Free Service',
          'intervalKm': 500,
          'maintenanceItems': <dynamic>[],
        },
      ],
};

void main() {
  const String vehicleId = 'ktm_390_duke_399';

  for (final String tier in const <String>['economy', 'mid-range', 'premium']) {
    test('$tier parses unchanged', () {
      final rule = ServiceIntervalRule.fromMap(vehicleId, ruleMap(tier));

      expect(rule.costTier, tier);
      expect(rule.vehicleId, vehicleId);
      expect(rule.serviceSchedule.single.serviceNumber, 1);
    });
  }

  for (final String bad in const <String>['medium', 'Premium']) {
    test('$bad produces the typed failure', () {
      // Caught rather than matched with throwsA, so the assertions below read
      // typed members. A matcher on the message would pass for wrong reasons.
      Object? thrown;
      try {
        ServiceIntervalRule.fromMap(vehicleId, ruleMap(bad));
      } catch (error) {
        thrown = error;
      }

      expect(
        thrown,
        isA<MalformedReferenceDataFailure>(),
        reason: '$bad must be rejected — not economy|mid-range|premium',
      );
      final failure = thrown as MalformedReferenceDataFailure;

      expect(failure.field, 'costTier');
      expect(failure.vehicleId, vehicleId);
      expect(failure.offendingValue, bad);

      // Rider-facing: none of it, not even the field name or the document id.
      expect(failure.message, isNot(contains(bad)));
      expect(failure.message, isNot(contains('costTier')));
      expect(failure.message, isNot(contains(vehicleId)));
      expect(failure.message, isNot(contains('TypeError')));
      expect(failure.message, isNot(contains('Exception')));
      expect(failure.message, isNot(contains('subtype')));

      // Still a subtype, which is what lets the repository rethrow it
      // unflattened without being touched.
      expect(failure, isA<MaintenanceFailure>());
      expect(failure.code, 'malformed-reference-data');
    });
  }

  test('the offending value and the vehicleId reach the log in full', () {
    // debugPrint is a reassignable global and the only logging boundary this
    // app has — reference_data_hydrator.dart:113 is the sole other call to it.
    // Swapping it is cheaper than adding a logger to prove the failure carries
    // what a log needs.
    final List<String> logged = <String>[];
    final DebugPrintCallback original = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => logged.add(message!);
    addTearDown(() => debugPrint = original);

    try {
      ServiceIntervalRule.fromMap(vehicleId, ruleMap('medium'));
    } catch (error) {
      debugPrint('Reference rule rejected: $error');
    }

    expect(logged.single, contains('costTier'));
    expect(logged.single, contains('medium'));
    expect(logged.single, contains(vehicleId));
  });

  // T-112 — provenance is a pass-through, so what these prove is that nothing
  // in the parse drops it and that a blank one is refused rather than shown.

  test('provenance survives the parse', () {
    final rule = ServiceIntervalRule.fromMap(vehicleId, ruleMap('premium'));

    expect(rule.lastVerified, '2026-08-17');
    expect(rule.source['sourceUrl'], 'https://www.ktm.com/en-in');
    expect(rule.source['sourceTitle'], "KTM 390 Duke Owner's Manual");
  });

  // NOT NULL on the column stops null; it does not stop any of these.
  for (final Object? bad in const <Object?>[null, '', '   ', 20260817]) {
    test('lastVerified=${bad ?? 'null'} produces the typed failure', () {
      Object? thrown;
      try {
        ServiceIntervalRule.fromMap(
          vehicleId,
          ruleMap('premium', lastVerified: bad),
        );
      } catch (error) {
        thrown = error;
      }

      expect(thrown, isA<MalformedReferenceDataFailure>());
      final failure = thrown as MalformedReferenceDataFailure;

      // Names the field and the document, not a generic error — the ticket's
      // second criterion, and the reason the field is typed rather than parsed
      // back out of the message.
      expect(failure.field, 'lastVerified');
      expect(failure.vehicleId, vehicleId);
      expect(failure.offendingValue, bad);
      expect(failure.code, 'malformed-reference-data');
      expect(failure, isA<MaintenanceFailure>());
    });
  }

  for (final Object? bad in const <Object?>[
    null,
    <String, dynamic>{},
    'owner manual',
  ]) {
    test('source=$bad produces the typed failure', () {
      Object? thrown;
      try {
        ServiceIntervalRule.fromMap(vehicleId, ruleMap('premium', source: bad));
      } catch (error) {
        thrown = error;
      }

      expect(thrown, isA<MalformedReferenceDataFailure>());
      final failure = thrown as MalformedReferenceDataFailure;

      expect(failure.field, 'source');
      expect(failure.vehicleId, vehicleId);
      expect(failure.offendingValue, bad);
      expect(failure.code, 'malformed-reference-data');
    });
  }

  test('the tier is still rejected before provenance is looked at', () {
    // Order matters only because the failure names one field: a document that
    // is wrong in two places must not report the second one.
    Object? thrown;
    try {
      ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap('medium', lastVerified: ''),
      );
    } catch (error) {
      thrown = error;
    }

    expect((thrown as MalformedReferenceDataFailure).field, 'costTier');
  });

  group('serviceType parsing', () {
    Map<String, dynamic> scheduleWithType(String? type) {
      final map = <String, dynamic>{
        'serviceNumber': 1,
        'serviceLabel': '1st Service',
        'intervalKm': 500,
      };
      if (type != null) map['serviceType'] = type;
      return map;
    }

    test('configured free entry retains free', () {
      final rule = ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap('premium', serviceSchedule: <dynamic>[scheduleWithType('free')]),
      );
      expect(rule.serviceSchedule.single.serviceType, 'free');
    });

    test('configured paid entry retains paid', () {
      final rule = ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap('premium', serviceSchedule: <dynamic>[scheduleWithType('paid')]),
      );
      expect(rule.serviceSchedule.single.serviceType, 'paid');
    });

    test('missing serviceType is uncertain null, never defaulted', () {
      final rule = ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap('premium', serviceSchedule: <dynamic>[scheduleWithType(null)]),
      );
      expect(rule.serviceSchedule.single.serviceType, isNull);
    });

    test('blank serviceType is uncertain null, never defaulted', () {
      final rule = ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap('premium', serviceSchedule: <dynamic>[scheduleWithType('')]),
      );
      expect(rule.serviceSchedule.single.serviceType, isNull);
    });

    test('invalid serviceType is uncertain null, never defaulted', () {
      final rule = ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap(
          'premium',
          serviceSchedule: <dynamic>[scheduleWithType('foo')],
        ),
      );
      expect(rule.serviceSchedule.single.serviceType, isNull);
    });

    test('classifications survive the parse unchanged', () {
      final rule = ServiceIntervalRule.fromMap(
        vehicleId,
        ruleMap(
          'premium',
          serviceSchedule: <dynamic>[
            scheduleWithType('free'),
            scheduleWithType('paid'),
            scheduleWithType(null),
          ],
        ),
      );
      final types = rule.serviceSchedule.map((e) => e.serviceType).toList();
      expect(types, <String?>['free', 'paid', null]);
    });
  });
}
