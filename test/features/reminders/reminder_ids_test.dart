// T-315 — deterministic notification IDs.
//
// Same entity → same string id and same int id, across calls and across
// processes (FNV-1a has no seed). Different user or entity → different id,
// so two accounts can never cancel or replace each other's notifications.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/reminders/domain/desired_reminder.dart';

void main() {
  test('same service entity yields the same ids', () {
    expect(
      serviceReminderId('uid-1', 'bike-1', 3),
      serviceReminderId('uid-1', 'bike-1', 3),
    );
    expect(
      reminderIntId(serviceReminderId('uid-1', 'bike-1', 3)),
      reminderIntId(serviceReminderId('uid-1', 'bike-1', 3)),
    );
  });

  test('service ids use the svc: namespace', () {
    expect(serviceReminderId('uid-1', 'bike-1', 3), 'svc:uid-1:bike-1:3');
  });

  test('document ids use the doc: namespace', () {
    expect(
      documentReminderId('uid-1', 'bike-1', 'doc-abc'),
      'doc:uid-1:bike-1:doc-abc',
    );
    expect(
      reminderIntId(documentReminderId('uid-1', 'bike-1', 'doc-abc')),
      reminderIntId(documentReminderId('uid-1', 'bike-1', 'doc-abc')),
    );
  });

  test('coverage ids use the cov: namespace', () {
    expect(coverageReminderId('uid-1', 7), 'cov:uid-1:7');
  });

  test('different users never share an id', () {
    expect(
      serviceReminderId('uid-1', 'bike-1', 1),
      isNot(serviceReminderId('uid-2', 'bike-1', 1)),
    );
    expect(
      reminderIntId(serviceReminderId('uid-1', 'bike-1', 1)),
      isNot(
        reminderIntId(serviceReminderId('uid-2', 'bike-1', 1)),
      ),
    );
    expect(
      documentReminderId('uid-1', 'bike-1', 'd'),
      isNot(documentReminderId('uid-2', 'bike-1', 'd')),
    );
    expect(
      coverageReminderId('uid-1', 1),
      isNot(coverageReminderId('uid-2', 1)),
    );
  });

  test('different entities of one user never share an id', () {
    expect(
      serviceReminderId('uid-1', 'bike-1', 1),
      isNot(serviceReminderId('uid-1', 'bike-1', 2)),
    );
    expect(
      serviceReminderId('uid-1', 'bike-1', 1),
      isNot(serviceReminderId('uid-1', 'bike-2', 1)),
    );
    expect(
      documentReminderId('uid-1', 'bike-1', 'd1'),
      isNot(documentReminderId('uid-1', 'bike-1', 'd2')),
    );
    expect(
      coverageReminderId('uid-1', 1),
      isNot(coverageReminderId('uid-1', 2)),
    );
  });

  test('reminderBelongsTo scopes ids to their owner', () {
    expect(reminderBelongsTo('svc:uid-1:bike-1:1', 'uid-1'), isTrue);
    expect(reminderBelongsTo('doc:uid-1:bike-1:d', 'uid-1'), isTrue);
    expect(reminderBelongsTo('cov:uid-1:7', 'uid-1'), isTrue);
    expect(reminderBelongsTo('svc:uid-2:bike-1:1', 'uid-1'), isFalse);
    // A uid that merely prefix-matches must not claim the id.
    expect(reminderBelongsTo('svc:uid-11:bike-1:1', 'uid-1'), isFalse);
    expect(reminderBelongsTo('cov:uid-1:7', 'uid-2'), isFalse);
  });

  test('integer ids fit the plugin signed 32-bit range', () {
    // The production plugin rejects ids outside [-2^31, 2^31 - 1];
    // FNV-1a masked to 31 bits stays non-negative and in range,
    // including for previously-overflowing inputs like cov:uid-1:9.
    const maxSigned32 = 2147483647;
    for (final id in [
      serviceReminderId('uid-1', 'bike-1', 1),
      documentReminderId('uid-1', 'bike-1', 'doc-abc'),
      coverageReminderId('uid-1', 9),
      coverageReminderId('uid-2', 9),
      serviceReminderId('QqRa33KIm0RhLhMS7YVlB5hSjag1', 't302-bike-b', 1),
    ]) {
      final intId = reminderIntId(id);
      expect(intId, greaterThanOrEqualTo(0));
      expect(intId, lessThanOrEqualTo(maxSigned32));
    }
  });
}
