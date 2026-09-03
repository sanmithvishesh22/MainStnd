// T-103 — the typed failure for a malformed reference document.
//
// Every member is read off the typed object; nothing here matches the message
// text, which is the whole point of the ticket's third criterion.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/maintenance/domain/maintenance_failure.dart';
import 'package:mainstnd/features/maintenance/domain/models/service_interval_rule.dart';

/// The shape service_interval_rules_repository.dart:39 hands fromMap, with the
/// tier under test dropped in. One schedule entry is enough — the ascending
/// sort is the repository test's business, not this file's.
Map<String, dynamic> ruleMap(Object? costTier) => <String, dynamic>{
  'costTier': costTier,
  'serviceSchedule': const <dynamic>[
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
}
