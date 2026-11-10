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

  /// The odometer this anchor records: the latest relevant record's
  /// reading when [fromHistory]; otherwise the bike's initial odometer
  /// (0 for bikes created before the field was collected). On the
  /// no-history path the distance arithmetic itself is 0-based —
  /// configured triggers are absolute vehicle-life positions (T-307
  /// D8) — so this value is the recorded baseline, not an offset.
  final int odometerKm;

  /// True when anchored on a real service record, false when anchored
  /// on the purchase date with no history behind it. An
  /// initial-odometer baseline is still an estimate (no history), so
  /// it reads false here.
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
/// With qualifying history, intervals are RELATIVE: a service comes due
/// at anchor + interval, where the anchor is the latest relevant service
/// record (date and odometer). With no history the frame is POSITIONAL
/// (T-307 D8): the trigger applies at its configured point on the
/// vehicle-life line.
///
/// Stored schedule triggers are CUMULATIVE thresholds from km 0 / day 0
/// (see ServiceScheduleEntry). With no qualifying history: when the bike
/// records an initial odometer, triggers at or behind it are skipped
/// for selection ([nextDueEntry]) and the first trigger strictly ahead
/// is evaluated at its own position ([computeStatus], base 0); a bike
/// with no recorded baseline keeps the legacy fallback (first trigger
/// from km 0). With qualifying history the T-307 anchor rules apply
/// unchanged.
///
/// When the completed count runs past the last stored service, the next
/// occurrence is DERIVED from the interval between the last two
/// configured triggers and continues indefinitely (see
/// [recurringTriggerInterval] and [nextDueEntry]). Derived occurrences
/// are reminder-only: they never create service-history records. In the
/// D8 baseline path they carry continued positions instead of steps.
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
  ///
  /// **Beyond the stored schedule:** when the next number runs past
  /// the last stored service, the occurrence is derived from the
  /// recurring interval between the last two configured triggers
  /// (see [recurringTriggerInterval]) and continues indefinitely —
  /// one derived entry per number, so completing a derived service
  /// (by recording it with that number) advances to the next derived
  /// one. Returns null only when no interval can be derived: an
  /// empty schedule, a single-entry schedule, or equal / missing /
  /// invalid / non-monotonic final triggers. Gaps *inside* the
  /// schedule still return null (nothing invented for a missing
  /// configured service).
  ///
  /// **No history, recorded baseline (T-307 D8):** when [records] is
  /// empty and [initialOdometerKm] is a recorded initial odometer, the
  /// next service is chosen POSITIONALLY instead: configured triggers at
  /// or behind the baseline are skipped for selection only and the
  /// earliest trigger strictly ahead of it is next. When every
  /// configured trigger is behind the baseline, the D7 recurrence
  /// continues from the last configured trigger in whole steps until an
  /// occurrence's km position clears the baseline; nothing is derived
  /// when no reliable interval exists. Skipped entries are never mutated
  /// or treated as completed, and configured entries are returned as the
  /// stored schedule objects themselves.
  ServiceScheduleEntry? nextDueEntry({
    required ServiceIntervalRule rule,
    required List<ServiceRecord> records,
    int? initialOdometerKm,
  }) {
    if (rule.serviceSchedule.isEmpty) return null;

    // T-307 D8 (option C): no qualifying history + a recorded baseline
    // selects positionally. A non-empty records list always supplies the
    // D2/D3 anchor for the count-selected entry, so history never takes
    // this branch.
    if (records.isEmpty && initialOdometerKm != null) {
      return _nextDueAfterBaseline(
        rule: rule,
        initialOdometerKm: initialOdometerKm,
      );
    }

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
    // No stored entry for nextNumber. A gap inside the schedule means
    // a missing configured service — still nothing to remind about.
    final lastStored = rule.serviceSchedule.last;
    if (nextNumber <= lastStored.serviceNumber) return null;
    // Past the end: derive from the last two CONFIGURED triggers.
    // Fewer than two stored entries means no interval exists.
    if (rule.serviceSchedule.length < 2) return null;
    final recurring = recurringTriggerInterval(
      schedule: rule.serviceSchedule,
    );
    if (recurring == null) return null;
    // Derived occurrences continue the schedule past its last configured
    // entry. Per T-307 D7 they are classified `paid` — a continuation past
    // the explicitly configured free-service schedule — carry the neutral
    // label `Service N`, empty maintenance items, and never claim `free`.
    // They are reminder-only and never become service-history records.
    return ServiceScheduleEntry(
      serviceNumber: nextNumber,
      serviceLabel: 'Service $nextNumber',
      intervalKm: recurring.km,
      intervalDays: recurring.days,
      maintenanceItems: const [],
      serviceType: 'paid',
    );
  }

  /// T-307 D8 selection for a bike with no qualifying history and a
  /// recorded initial odometer: the earliest configured trigger strictly
  /// ahead of the baseline, else the first recurrence-continued
  /// occurrence strictly ahead of it.
  ///
  /// Never mutates the stored schedule — configured entries are returned
  /// as they are stored, with their own label, classification and
  /// maintenance items. An entry with no km trigger has no position to
  /// compare and is never skipped. The continuation follows D7's
  /// derived-occurrence contract (`paid`, `Service N`, no items, no
  /// history) with the last configured trigger standing in for the
  /// absent previous service: whole recurring steps until the km
  /// position clears the baseline, and the day position advanced by the
  /// same number of day steps. Returns null when nothing reliable can be
  /// derived (single-entry or empty schedule; no usable final pair).
  ServiceScheduleEntry? _nextDueAfterBaseline({
    required ServiceIntervalRule rule,
    required int initialOdometerKm,
  }) {
    for (final entry in rule.serviceSchedule) {
      final km = entry.intervalKm;
      if (km == null || km > initialOdometerKm) return entry;
    }

    // Every configured trigger is at or behind the baseline (so the last
    // entry has a km trigger). Continue the schedule per D7.
    if (rule.serviceSchedule.length < 2) return null;
    final recurring = recurringTriggerInterval(
      schedule: rule.serviceSchedule,
    );
    if (recurring == null) return null;

    final last = rule.serviceSchedule.last;
    // Reaching here means no entry was km-less (each would have been
    // returned above), so the last entry's km trigger is present.
    final lastKm = last.intervalKm!;
    final recurringKm = recurring.km;
    final recurringDays = recurring.days;

    // The km dimension drives the skip; a km-less continuation cannot be
    // behind the odometer, so it is used as-is (one step).
    var steps = 1;
    if (recurringKm != null) {
      while (lastKm + steps * recurringKm <= initialOdometerKm) {
        steps++;
      }
    }
    final number = last.serviceNumber + steps;
    return ServiceScheduleEntry(
      serviceNumber: number,
      serviceLabel: 'Service $number',
      intervalKm: recurringKm == null ? null : lastKm + steps * recurringKm,
      intervalDays: recurringDays == null
          ? null
          : last.intervalDays! + steps * recurringDays,
      maintenanceItems: const [],
      serviceType: 'paid',
    );
  }

  /// Recurring interval between the last two CONFIGURED schedule
  /// triggers, used to continue reminders past the stored schedule.
  ///
  /// Stored triggers are cumulative thresholds from km 0 / day 0, so
  /// the recurring step is last-minus-previous per dimension — the
  /// actual final difference, never an assumed constant. Each
  /// dimension is derived independently: a dimension whose final pair
  /// is missing, equal, or non-monotonic yields null for that
  /// dimension only (the other dimension still continues). Returns
  /// null altogether when neither dimension yields an interval, or
  /// when the schedule holds fewer than two entries.
  ///
  /// Set [cumulative] to false only for increment-styled data (each
  /// stored value already a per-service step): the recurring interval
  /// is then the last configured increment, not a subtraction. No
  /// stored schedule in the current dataset uses that shape (seed,
  /// model docs, and converter output are all cumulative thresholds),
  /// so production always uses the default; the branch exists so the
  /// relative rule is implemented rather than assumed away.
  ({int? km, int? days})? recurringTriggerInterval({
    required List<ServiceScheduleEntry> schedule,
    bool cumulative = true,
  }) {
    if (schedule.length < 2) return null;
    final previous = schedule[schedule.length - 2];
    final last = schedule[schedule.length - 1];

    int? km;
    int? days;
    if (cumulative) {
      km = _cumulativeStep(previous.intervalKm, last.intervalKm);
      days = _cumulativeStep(previous.intervalDays, last.intervalDays);
    } else {
      km = _positiveOrNull(last.intervalKm);
      days = _positiveOrNull(last.intervalDays);
    }
    if (km == null && days == null) return null;
    return (km: km, days: days);
  }

  /// One cumulative step: last-minus-previous, or null when the pair
  /// cannot safely produce an interval (missing, non-positive,
  /// equal, or non-monotonic final triggers).
  int? _cumulativeStep(int? previous, int? last) {
    if (previous == null || last == null) return null;
    if (previous < 0 || last <= 0) return null;
    final step = last - previous;
    if (step <= 0) return null;
    return step;
  }

  /// A directly usable increment, or null when missing/non-positive.
  int? _positiveOrNull(int? value) {
    if (value == null || value <= 0) return null;
    return value;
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
  /// Falls back to the purchase date (odometer: the bike's initial
  /// odometer when known, else zero for bikes predating that capture)
  /// when no relevant record exists, and to null when there is
  /// neither history nor purchase date.
  ///
  /// History always wins when it qualifies: a relevant record takes
  /// precedence over the initial-odometer baseline, and a trigger
  /// sitting below the initial odometer never counts as completed —
  /// only a real record anchors. Under T-307 D8 such a trigger is
  /// instead skipped for selection (see [nextDueEntry]).
  StatusAnchor? anchorFor({
    required ServiceScheduleEntry entry,
    required List<ServiceRecord> records,
    required DateTime? purchaseDate,
    int? initialOdometerKm,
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
        odometerKm: initialOdometerKm ?? 0,
        fromHistory: false,
      );
    }
    return null;
  }

  /// Computes the reminder for [entry] given the bike's current state.
  ///
  /// Anchors on the latest relevant service record by date, or on the
  /// purchase date (with the initial-odometer baseline) with no
  /// history ([anchorFor]). Returns null when no anchor exists at
  /// all. Overdue magnitudes are clamped to one interval of their own
  /// trigger (T-307 new-rule guard, applied universally — see below).
  ///
  /// Distance arithmetic (T-307 D8): history-anchored entries keep the
  /// D2 form, `(anchor odometer + interval) − current`; with no
  /// qualifying history the base is km 0 — configured triggers are
  /// absolute vehicle-life positions, and [entry] is expected to come
  /// from [nextDueEntry]'s baseline selection. Date arithmetic is
  /// unchanged: anchor date + the entry's own day threshold.
  ///
  /// [currentOdometerKm] describes the bike "now" — this method doesn't
  /// fetch anything, it's pure arithmetic against what's passed in.
  /// [initialOdometerKm] is the creation-time reading; it is recorded
  /// on the anchor when no qualifying history exists (and drives
  /// selection in [nextDueEntry]). It never overrides a history anchor
  /// and is never mistaken for the latest odometer.
  ServiceReminder? computeStatus({
    required ServiceScheduleEntry entry,
    required List<ServiceRecord> records,
    required DateTime? purchaseDate,
    required int currentOdometerKm,
    int? initialOdometerKm,
    DateTime? now,
  }) {
    final anchor = anchorFor(
      entry: entry,
      records: records,
      purchaseDate: purchaseDate,
      initialOdometerKm: initialOdometerKm,
    );
    if (anchor == null) return null;
    final today = now ?? DateTime.now();

    // T-307 D8: the history path measures from the anchor reading; the
    // no-history path evaluates triggers at their absolute positions
    // (base km 0), with the initial odometer used for selection only.
    final int distanceBaseKm = anchor.fromHistory ? anchor.odometerKm : 0;

    int? kmRemaining = entry.intervalKm == null
        ? null
        : (distanceBaseKm + entry.intervalKm!) - currentOdometerKm;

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
    int? initialOdometerKm,
    DateTime? now,
  }) {
    return computeStatus(
      entry: entry,
      records: const [],
      purchaseDate: purchaseDate,
      currentOdometerKm: currentOdometerKm,
      initialOdometerKm: initialOdometerKm,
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
