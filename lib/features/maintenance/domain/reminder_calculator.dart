import 'models/service_interval_rule.dart';
import 'models/service_record.dart';

/// How urgent a computed reminder is.
enum ReminderUrgency {
  /// Neither trigger has fired yet.
  upcoming,

  /// At least one trigger has fired (km reached, or date passed).
  due,

  /// Significantly overdue — see [ReminderCalculator.overdueKmBuffer]
  /// / [ReminderCalculator.overdueDaysBuffer] for the thresholds.
  overdue,
}

/// Which trigger caused [ReminderUrgency.due] or [.overdue] — useful
/// for UI copy ("due by mileage" vs "due by date") without the UI
/// layer re-deriving it.
enum TriggerReason { mileage, time, both, none }

/// The computed reminder for a single upcoming service.
class ServiceReminder {
  const ServiceReminder({
    required this.scheduleEntry,
    required this.urgency,
    required this.triggerReason,
    this.kmRemaining,
    this.daysRemaining,
  });

  final ServiceScheduleEntry scheduleEntry;
  final ReminderUrgency urgency;
  final TriggerReason triggerReason;

  /// Null if this service has no km trigger at all. Negative once
  /// overdue by distance.
  final int? kmRemaining;

  /// Null if this service has no date trigger at all. Negative once
  /// overdue by date.
  final int? daysRemaining;
}

/// Computes the next-due service reminder for a bike, implementing
/// the "whichever trigger occurs first" rule from schema v1.1
/// Section 4.
///
/// Deliberately has zero Firebase/Firestore dependency — takes plain
/// values in, returns a plain result. Keeps this testable with plain
/// unit tests (no emulator needed) and reusable outside a Riverpod
/// provider if that's ever useful (e.g. a background notification
/// check).
class ReminderCalculator {
  const ReminderCalculator();

  /// Once a service is this many km or more overdue, urgency escalates
  /// from `due` to `overdue`. Chosen as a starting point, not derived
  /// from any spec — adjust freely, this is a single constant to tune.
  static const int overdueKmBuffer = 500;

  /// Same idea, for the time trigger.
  static const int overdueDaysBuffer = 14;

  /// Returns the next service that's not yet completed, or null if
  /// every service in the schedule has already been completed (or the
  /// schedule is empty).
  ///
  /// **How "next" is determined:** looks for the highest
  /// [ServiceRecord.serviceNumber] among [records] that matches a real
  /// entry in [rule.serviceSchedule], and returns the entry right
  /// after it. If no record has a serviceNumber set (common for
  /// records created before that field existed, or genuinely
  /// off-schedule work), falls back to `records.length` as the count
  /// of completed services — i.e. assumes services are being done in
  /// order, which holds for the common case but not for someone who
  /// skips around. This fallback is a deliberate simplification, not
  /// an oversight — flagged here so it's not silently trusted for
  /// something like warranty compliance without acknowledging the
  /// assumption.
  ServiceScheduleEntry? nextDueEntry({
    required ServiceIntervalRule rule,
    required List<ServiceRecord> records,
  }) {
    if (rule.serviceSchedule.isEmpty) return null;

    final explicitNumbers = records
        .map((r) => r.serviceNumber)
        .whereType<int>()
        .toSet();

    final int completedCount;
    if (explicitNumbers.isNotEmpty) {
      completedCount = explicitNumbers.reduce((a, b) => a > b ? a : b);
    } else {
      completedCount = records.length;
    }

    final nextNumber = completedCount + 1;
    for (final entry in rule.serviceSchedule) {
      if (entry.serviceNumber == nextNumber) return entry;
    }
    // No schedule entry for nextNumber — either every scheduled
    // service is done, or the schedule has a gap. Either way, there's
    // nothing to remind about from this data.
    return null;
  }

  /// Computes the reminder for [entry] given the bike's current state.
  ///
  /// [purchaseDate] and [currentOdometerKm] describe the bike "now" —
  /// this method doesn't fetch anything, it's pure arithmetic against
  /// what's passed in.
  ServiceReminder computeReminder({
    required ServiceScheduleEntry entry,
    required DateTime purchaseDate,
    required int currentOdometerKm,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();

    final int? kmRemaining = entry.intervalKm == null
        ? null
        : entry.intervalKm! - currentOdometerKm;

    final int? daysRemaining;
    if (entry.intervalDays == null) {
      daysRemaining = null;
    } else {
      final dueDate = purchaseDate.add(Duration(days: entry.intervalDays!));
      daysRemaining = dueDate.difference(today).inDays;
    }

    final kmTriggered = kmRemaining != null && kmRemaining <= 0;
    final timeTriggered = daysRemaining != null && daysRemaining <= 0;

    final TriggerReason reason;
    if (kmTriggered && timeTriggered) {
      reason = TriggerReason.both;
    } else if (kmTriggered) {
      reason = TriggerReason.mileage;
    } else if (timeTriggered) {
      reason = TriggerReason.time;
    } else {
      reason = TriggerReason.none;
    }

    final urgency = _urgencyFor(
      kmRemaining: kmRemaining,
      daysRemaining: daysRemaining,
    );

    return ServiceReminder(
      scheduleEntry: entry,
      urgency: urgency,
      triggerReason: reason,
      kmRemaining: kmRemaining,
      daysRemaining: daysRemaining,
    );
  }

  ReminderUrgency _urgencyFor({
    required int? kmRemaining,
    required int? daysRemaining,
  }) {
    final kmOverdue = kmRemaining != null && kmRemaining <= -overdueKmBuffer;
    final daysOverdue =
        daysRemaining != null && daysRemaining <= -overdueDaysBuffer;
    if (kmOverdue || daysOverdue) return ReminderUrgency.overdue;

    final kmDue = kmRemaining != null && kmRemaining <= 0;
    final daysDue = daysRemaining != null && daysRemaining <= 0;
    if (kmDue || daysDue) return ReminderUrgency.due;

    return ReminderUrgency.upcoming;
  }
}
