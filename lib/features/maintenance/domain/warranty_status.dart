// T-308 — warranty-status computation.
//
// Pure and Firebase-free: takes a warranty rule, the bike's purchase
// date and current odometer, and the T-307 reminder (for missed-service
// risk only). Returns a coverage verdict plus an optional risk
// statement. Never a void/invalid/cancelled verdict — those words do
// not appear here on purpose (liability, not a bug).

import 'models/warranty_rule.dart';
import 'reminder_calculator.dart';

/// Warranty coverage verdict. `unknown` is explicit: the inputs cannot
/// establish coverage either way.
enum WarrantyCoverage {
  /// Inside every applicable limit.
  within,

  /// Past the time limit (purchase date + period months).
  exceededTime,

  /// Past the distance limit (purchase odometer + period km).
  exceededMileage,

  /// Cannot be established: no usable limits, or no purchase date to
  /// anchor them.
  unknown,
}

/// Which exceeded limit is reported when coverage lapses. Time is
/// checked first: when both limits are exceeded, the calendar expiry
/// is the unambiguous legal boundary, so it is reported.
enum WarrantyLimit { time, mileage }

class WarrantyStatus {
  const WarrantyStatus({
    required this.coverage,
    this.limitingLimit,
    required this.missedServiceRisk,
  });

  final WarrantyCoverage coverage;

  /// Set exactly when [coverage] is [WarrantyCoverage.exceededTime] or
  /// [WarrantyCoverage.exceededMileage].
  final WarrantyLimit? limitingLimit;

  /// True only when a service is overdue beyond the rule's
  /// paid-service window (locked T-308 rule). A risk statement, never
  /// a void verdict.
  final bool missedServiceRisk;
}

/// Computes warranty status. All date arithmetic uses [now] (defaults
/// to the device clock); all thresholds come from [rule].
///
/// - No purchase date → [WarrantyCoverage.unknown] (time needs it, and
///   mileage anchors on the purchase odometer contract, 0 km).
/// - No usable limits (both null) → unknown.
/// - Otherwise each present dimension is evaluated; time is reported
///   first when both lapse.
/// - Missed-service risk reads the T-307 reminder's overdue duration
///   ([ServiceReminder.daysRemaining] negated) against
///   [WarrantyRule.paidServiceWindowDays]: strictly beyond the window
///   risks, exactly at it does not, and a null window asserts nothing.
WarrantyStatus computeWarrantyStatus({
  required WarrantyRule rule,
  required DateTime? purchaseDate,
  required int currentOdometerKm,
  required ServiceReminder? reminder,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();

  bool timeExceeded = false;
  if (rule.warrantyPeriodMonths != null && purchaseDate != null) {
    final expiry = DateTime(
      purchaseDate.year,
      purchaseDate.month + rule.warrantyPeriodMonths!,
      purchaseDate.day,
    );
    timeExceeded = today.isAfter(expiry);
  }

  bool mileageExceeded = false;
  if (rule.warrantyPeriodKm != null && purchaseDate != null) {
    mileageExceeded = currentOdometerKm > rule.warrantyPeriodKm!;
  }

  if (purchaseDate == null ||
      (rule.warrantyPeriodMonths == null &&
          rule.warrantyPeriodKm == null)) {
    return const WarrantyStatus(
      coverage: WarrantyCoverage.unknown,
      missedServiceRisk: false,
    );
  }

  WarrantyCoverage coverage = WarrantyCoverage.within;
  WarrantyLimit? limitingLimit;
  if (timeExceeded) {
    coverage = WarrantyCoverage.exceededTime;
    limitingLimit = WarrantyLimit.time;
  } else if (mileageExceeded) {
    coverage = WarrantyCoverage.exceededMileage;
    limitingLimit = WarrantyLimit.mileage;
  }

  var missedServiceRisk = false;
  final window = rule.paidServiceWindowDays;
  // Overdue duration in days, from the T-307 reminder's own remaining
  // figure — never recomputed here. Strictly beyond the window risks;
  // exactly at it does not; a null window asserts nothing.
  final daysOverdue = reminder?.daysRemaining != null
      ? -reminder!.daysRemaining!
      : null;
  if (window != null && daysOverdue != null && daysOverdue > window) {
    missedServiceRisk = true;
  }

  return WarrantyStatus(
    coverage: coverage,
    limitingLimit: limitingLimit,
    missedServiceRisk: missedServiceRisk,
  );
}
