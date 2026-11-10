// T-315 — desired-reminder builders and copy.
//
// Pure unit tests (no database, no plugin): the scheduling layer consumes
// T-307/T-311 values through these builders, so timing, honest estimated
// wording, and privacy-safe copy are pinned here.

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/reminders/domain/desired_reminder.dart';

void main() {
  group('locked lead-time defaults', () {
    test('service 7d, insurance 30d, PUC 30d, coverage 0d', () {
      expect(ReminderLeadDefaults.serviceDays, 7);
      expect(ReminderLeadDefaults.insuranceDays, 30);
      expect(ReminderLeadDefaults.pucDays, 30);
      expect(ReminderLeadDefaults.coverageDays, 0);
    });
  });

  group('buildServiceDesired', () {
    final now = DateTime(2026, 6, 1, 12);

    DesiredReminder? build({
      int? kmRemaining,
      int? daysRemaining,
      bool isOverdue = false,
      bool isEstimated = false,
      int leadDays = 7,
    }) => buildServiceDesired(
      uid: 'uid-1',
      bikeId: 'bike-1',
      bikeLabel: 'KTM 390 Duke',
      serviceNumber: 3,
      serviceLabel: '3rd Service',
      kmRemaining: kmRemaining,
      daysRemaining: daysRemaining,
      isOverdue: isOverdue,
      isEstimated: isEstimated,
      leadDays: leadDays,
      now: now,
    );

    test('time-based reminder fires at due minus lead', () {
      final item = build(daysRemaining: 10)!;
      // Due 2026-06-11, lead 7 → fires 2026-06-04.
      expect(item.fireAt, DateTime(2026, 6, 4));
      expect(item.id, 'svc:uid-1:bike-1:3');
      expect(item.ownerUid, 'uid-1');
      expect(item.category, ReminderCategory.service);
    });

    test('overdue state follows the T-307 input, not local math', () {
      expect(build(daysRemaining: -5)!.title, 'Service due');
      expect(
        build(daysRemaining: -5, isOverdue: true)!.title,
        'Service overdue',
      );
    });

    test('km-only rules cannot schedule advance reminders', () {
      expect(build(kmRemaining: 100), isNull);
    });

    test('an already-fired km trigger is due now', () {
      final atZero = build(kmRemaining: 0)!;
      expect(atZero.fireAt, now);
      expect(atZero.title, 'Service overdue');
      final negative = build(kmRemaining: -50)!;
      expect(negative.fireAt, now);
    });

    test('estimated reminders use the same path with honest copy', () {
      final estimated = build(daysRemaining: 10, isEstimated: true)!;
      expect(estimated.body, startsWith('Estimated '));
      final history = build(daysRemaining: 10)!;
      expect(history.body, isNot(startsWith('Estimated ')));
      // Same schedule, same id: no separate estimated path.
      expect(estimated.id, history.id);
      expect(estimated.fireAt, history.fireAt);
    });

    test('service copy names the obligation without identifiers', () {
      final item = build(daysRemaining: 10)!;
      expect(item.body, contains('3rd Service'));
      expect(item.body, contains('KTM 390 Duke'));
      expect(item.body, isNot(contains('bike-1')));
      expect(item.body, isNot(contains('uid-1')));
    });

    test('configured free service is shown as Free', () {
      final item = buildServiceDesired(
        uid: 'uid-1',
        bikeId: 'bike-1',
        bikeLabel: 'KTM 390 Duke',
        serviceNumber: 1,
        serviceLabel: '1st Service',
        kmRemaining: null,
        daysRemaining: 10,
        isOverdue: false,
        isEstimated: false,
        leadDays: 7,
        now: now,
        serviceType: 'free',
      )!;
      expect(item.body, contains('1st Service (Free)'));
    });

    test('configured paid service is shown as Paid', () {
      final item = buildServiceDesired(
        uid: 'uid-1',
        bikeId: 'bike-1',
        bikeLabel: 'KTM 390 Duke',
        serviceNumber: 2,
        serviceLabel: '2nd Service',
        kmRemaining: null,
        daysRemaining: 10,
        isOverdue: false,
        isEstimated: false,
        leadDays: 7,
        now: now,
        serviceType: 'paid',
      )!;
      expect(item.body, contains('2nd Service (Paid)'));
    });

    test('extrapolated paid service is shown as Paid', () {
      final item = buildServiceDesired(
        uid: 'uid-1',
        bikeId: 'bike-1',
        bikeLabel: 'KTM 390 Duke',
        serviceNumber: 5,
        serviceLabel: 'Service 5',
        kmRemaining: null,
        daysRemaining: 10,
        isOverdue: false,
        isEstimated: true,
        leadDays: 7,
        now: now,
        serviceType: 'paid',
      )!;
      expect(item.body, contains('Service 5 (Paid)'));
      expect(item.body, startsWith('Estimated '));
    });

    test('missing classification is shown as Not classified', () {
      final item = buildServiceDesired(
        uid: 'uid-1',
        bikeId: 'bike-1',
        bikeLabel: 'KTM 390 Duke',
        serviceNumber: 3,
        serviceLabel: '3rd Service',
        kmRemaining: null,
        daysRemaining: 10,
        isOverdue: false,
        isEstimated: false,
        leadDays: 7,
        now: now,
      )!;
      expect(item.body, contains('3rd Service (Not classified)'));
    });
  });

  group('buildDocumentDesired', () {
    final now = DateTime(2026, 6, 1, 12);

    DesiredReminder buildDoc({
      required bool isInsurance,
      required DateTime expiryDate,
      required int leadDays,
    }) => buildDocumentDesired(
      uid: 'uid-1',
      bikeId: 'bike-1',
      documentId: 'doc-abc',
      isInsurance: isInsurance,
      typeLabel: isInsurance ? 'Insurance' : 'Pollution Certificate (PUC)',
      expiryDate: expiryDate,
      leadDays: leadDays,
      now: now,
    );

    test('insurance fires at expiry minus the 30-day lead', () {
      final item = buildDoc(
        isInsurance: true,
        expiryDate: DateTime(2026, 7, 10),
        leadDays: 30,
      );
      expect(item.fireAt, DateTime(2026, 6, 10));
      expect(item.id, 'doc:uid-1:bike-1:doc-abc');
      expect(item.category, ReminderCategory.insurance);
      expect(item.title, 'Insurance expiring');
      expect(item.body, contains('39 days'));
    });

    test('PUC fires at expiry minus its own lead', () {
      final item = buildDoc(
        isInsurance: false,
        expiryDate: DateTime(2026, 7, 10),
        leadDays: 30,
      );
      expect(item.category, ReminderCategory.puc);
      expect(item.title, 'PUC expiring');
    });

    test('singular day copy', () {
      final item = buildDoc(
        isInsurance: true,
        expiryDate: DateTime(2026, 6, 2, 12),
        leadDays: 30,
      );
      expect(item.body, contains('1 day.'));
      expect(item.body, isNot(contains('days')));
    });

    test('expired documents say so honestly', () {
      final item = buildDoc(
        isInsurance: false,
        expiryDate: DateTime(2026, 5, 20),
        leadDays: 30,
      );
      expect(item.body, contains('has expired'));
    });

    test('document copy never carries the document number', () {
      final item = buildDoc(
        isInsurance: true,
        expiryDate: DateTime(2026, 7, 10),
        leadDays: 30,
      );
      expect(item.body, isNot(contains('doc-abc')));
    });
  });

  group('coverage copy', () {
    test('names the obligation, never identifying numbers', () {
      final item = ReminderCopy.coverage(
        uid: 'uid-1',
        captureId: 7,
        brand: 'Honda',
        model: 'Activa',
        fireAt: DateTime(2026, 6, 1),
      );
      expect(item.id, 'cov:uid-1:7');
      expect(item.category, ReminderCategory.coverage);
      expect(item.title, 'Service info available');
      expect(item.body, contains('Honda Activa'));
      expect(item.body, isNot(contains('7')));
      expect(item.body, isNot(contains('uid-1')));
    });
  });
}
