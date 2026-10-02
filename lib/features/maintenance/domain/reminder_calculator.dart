import 'models/service_interval_rule.dart';
import 'models/service_record.dart';

/// How urgent a computed reminder is (T-307: exactly the ticket's three
/// states — up-to-date, due soon, overdue).
enum ReminderUrgency {
  /// Neither trigger has fired and neither is inside its due-soon window.
  upToDate,

  /// Inside the due-soon window, or fired but still within the overdue
  /// buffers. The buffers keep their pre-T-307 meaning, so a just-fired
  /// trigger reads due soon, not overdue.
  dueSoon,

  /// A trigger fired beyond its overdue buffer. See
  /// [ReminderCalculator.overdueKmBuffer] /
  /// [ReminderCalculator.overdueDaysBuffer].
  overdue,
}

/// Which trigger caused the current urgency — useful for UI copy ("due
/// by mileage" vs "due by date") without the UI layer re-deriving it.
enum TriggerReason { mileage, time, both, none }

/// Where a computation anchored its distance/time arithmetic (T-307).
///
/// Carried on every [ServiceReminder] so T-314 can tell a
/// history-anchored answer from a purchase-anchored one without
/// recomputing.
class StatusAnchor {
  const StatusAnchor({
    required this.date,
    required this.odometerKm,
    required this.fromHistory,
  });

  /// The service date anchoring time arithmetic (latest relevant
  /// record's date, or the purchase date).
  final DateTime date;

  /// The odometer anchoring distance arithmetic (latest relevant
  /// record's reading, or 0 for a purchase anchor — purchase odometer
  /// is not collected).
  final int odometerKm;

  /// True when anchored on a real service record, false when anchored
  /// on the purchase date with no history behind it.
  final bool fromHistory;
}

/// The computed reminder for a single upcoming service.
class ServiceReminder {
  const ServiceReminder({
    required this.scheduleEntry,
    required this.urgency,
    required this.triggerReason,
    required this.anchor,
    this.kmRemaining,
    this.daysRemaining,
  });

  final ServiceScheduleEntry scheduleEntry;
  final ReminderUrgency urgency;
  final TriggerReason triggerReason;
  final StatusAnchor anchor;

  /// Null if this service has no km trigger at all. Negative once
  /// overdue by distance (clamped to one interval — see
  /// [ReminderCalculator]).
  final int? kmRemaining;

  /// Null if this service has no date trigger at all. Negative once
  /// overdue by date (clamped to one interval).
  final int? daysRemaining;
}

/// Explicit unknown (T-307): the bike cannot be evaluated — unresolved
/// vehicle or missing reference rules. Distinct from "nothing due"
/// ([ServiceKnown] with a null reminder) and from a genuine error
/// (which still throws). Pure and Firebase-free like everything here.
sealed class ServiceStatus {
  const ServiceStatus();
}

/// Evaluated: [reminder] is null when no anchor exists at all (no
/// relevant history and no purchase date) or when the schedule holds
/// nothing further.
class ServiceKnown extends ServiceStatus {
  const ServiceKnown(this.reminder);

  final ServiceReminder? reminder;
}

/// Unevaluable: unresolved vehicle or missing reference rules.
class ServiceUnknown extends ServiceStatus {
  const ServiceUnknown();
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
///
/// Intervals are RELATIVE: a service comes due at anchor + interval,
/// where the anchor is the latest relevant service (date and odometer)
/// or, with no history, the purchase date and odometer zero.
class ReminderCalculator {
  const ReminderCalculator();

  /// Once a service is this many km or more overdue, urgency escalates
  /// to `overdue`. Chosen as a starting point, not derived from any
  /// spec — adjust freely, this is a single constant to tune.
  static const int overdueKmBuffer = 500;

  /// Same idea, for the time trigger.
  static const int overdueDaysBuffer = 14;

  /// Inside how many km before a trigger the answer reads due soon.
  /// Mirrors [overdueKmBuffer]: no business threshold is documented
  /// for due-soon anywhere in the ticket or PRD, so the smallest
  /// deterministic choice consistent with the documented buffers is
  /// the same magnitude. Lead review: tune freely, single constant.
  static const int dueSoonKmWindow = 500;

  /// Same idea, for the time trigger. Mirrors [overdueDaysBuffer].
  /// Lead review: tune freely, single constant.
  static const int dueSoonDaysWindow = 14;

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
  /// assumption. Dates never decide POSITION here; they decide the
  /// ANCHOR (see [anchorFor]).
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

  /// Finds the arithmetic anchor for [entry]: the latest relevant
  /// service record BY SERVICE DATE — never array length, maximum
  /// service number, or insertion order. Relevant means the exact
  /// predecessor (serviceNumber one below the entry) or, failing that,
  /// unspecified work (null serviceNumber). Records numbered at or
  /// above the entry describe future-or-duplicate work, not the anchor.
  /// Back-dated rows participate by date like any other row: an older
  /// date simply loses the latest comparison instead of erroring.
  ///
  /// Falls back to the purchase date (odometer zero — purchase odometer
  /// is not collected) when no relevant record exists, and to null
  /// when there is neither history nor purchase date.
  StatusAnchor? anchorFor({
    required ServiceScheduleEntry entry,
    required List<ServiceRecord> records,
    required DateTime? purchaseDate,
  }) {
    ServiceRecord? latest;
    for (final record in records) {
      final number = record.serviceNumber;
      if (number != null && number >= entry.serviceNumber) continue;
      if (latest == null ||
          record.serviceDate.isAfter(latest.serviceDate)) {
        latest = record;
      }
    }
    if (latest != null) {
      return StatusAnchor(
        date: latest.serviceDate,
        odometerKm: latest.odometerKm,
        fromHistory: true,
      );
    }
    if (purchaseDate != null) {
      return StatusAnchor(
        date: purchaseDate,
        odometerKm: 0,
        fromHistory: false,
      );
    }
    return null;
  }

  /// Computes the reminder for [entry] given the bike's current state.
  ///
  /// Anchors on the latest relevant service record by date, or on the
  /// purchase date with no history ([anchorFor]). Returns null when no
  /// anchor exists at all. Overdue magnitudes are clamped to one
  /// interval of their own trigger (T-307 new-rule guard, applied
  /// universally — see below).
  ///
  /// [currentOdometerKm] describes the bike "now" — this method doesn't
  /// fetch anything, it's pure arithmetic against what's passed in.
  ServiceReminder? computeStatus({
    required ServiceScheduleEntry entry,
    required List<ServiceRecord> records,
    required DateTime? purchaseDate,
    required int currentOdometerKm,
    DateTime? now,
  }) {
    final anchor = anchorFor(
      entry: entry,
      records: records,
      purchaseDate: purchaseDate,
    );
    if (anchor == null) return null;
    final today = now ?? DateTime.now();

    int? kmRemaining = entry.intervalKm == null
        ? null
        : (anchor.odometerKm + entry.intervalKm!) - currentOdometerKm;

    int? daysRemaining;
    if (entry.intervalDays == null) {
      daysRemaining = null;
    } else {
      final dueDate = anchor.date.add(Duration(days: entry.intervalDays!));
      daysRemaining = dueDate.difference(today).inDays;
    }

    // New-rule guard (T-307, P2 live reference data): a freshly
    // introduced or corrected rule must never render an item more than
    // one interval overdue. Clamp each trigger's overdue magnitude to
    // its own interval. No pinning, no snapshots — the clamp is local
    // to this computation and leaves stored history untouched.
    if (kmRemaining != null && entry.intervalKm != null) {
      if (kmRemaining < -entry.intervalKm!) kmRemaining = -entry.intervalKm!;
    }
    if (daysRemaining != null && entry.intervalDays != null) {
      if (daysRemaining < -entry.intervalDays!) {
        daysRemaining = -entry.intervalDays!;
      }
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
      anchor: anchor,
      kmRemaining: kmRemaining,
      daysRemaining: daysRemaining,
    );
  }

  /// No-history convenience: identical to [computeStatus] with empty
  /// records, i.e. the purchase-date anchor. Kept so existing callers
  /// (and the purchase-anchored T-314 path) don't reconstruct it.
  ServiceReminder? computeReminder({
    required ServiceScheduleEntry entry,
    required DateTime purchaseDate,
    required int currentOdometerKm,
    DateTime? now,
  }) {
    return computeStatus(
      entry: entry,
      records: const [],
      purchaseDate: purchaseDate,
      currentOdometerKm: currentOdometerKm,
      now: now,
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

    final kmSoon =
        kmRemaining != null && kmRemaining <= dueSoonKmWindow;
    final daysSoon =
        daysRemaining != null && daysRemaining <= dueSoonDaysWindow;
    if (kmSoon || daysSoon) return ReminderUrgency.dueSoon;

    return ReminderUrgency.upToDate;
  }
}
