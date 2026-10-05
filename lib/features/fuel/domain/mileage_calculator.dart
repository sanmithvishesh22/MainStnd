import 'models/fill_up.dart';

/// One consecutive-fill-up mileage figure: the distance covered between two
/// consecutive valid fill-ups in the same odometer series, divided by the
/// litres added at the PREVIOUS fill-up (MainStnd semantics: fuel recorded
/// at one odometer point is consumed over the distance until the next
/// entry). Full-tank status is NOT required: partial fills are valid
/// inputs, and the figure is an average over the interval, not an exact
/// full-tank measurement.
class MileageInterval {
  const MileageInterval({
    required this.startOdometerKm,
    required this.endOdometerKm,
    required this.kmPerLitre,
  });

  /// Odometer at the starting fill-up (the anchor).
  final int startOdometerKm;

  /// Odometer at the ending fill-up.
  final int endOdometerKm;

  /// Average fuel efficiency for this interval, km per litre.
  final double kmPerLitre;
}

/// Computes fuel efficiency from consecutive fill-ups (approved supersede of
/// the former full-tank-to-full-tank rule: partial fills are valid).
///
/// Pure domain logic: plain [FillUp]s in, plain results out. No Drift,
/// Firestore, repository, persistence, or network. Mileage is always
/// computed, never stored.
class MileageCalculator {
  const MileageCalculator();

  /// Every consecutive-fill-up interval, in chronological order. Empty when
  /// there is no computable interval yet (e.g. only one fill-up).
  ///
  /// Rules:
  /// - Every fill-up anchors and can close an interval, regardless of
  ///   [FillUp.isFullTank], which is recorded but no longer gates.
  /// - The first fill-up of a series yields no figure -- it only anchors
  ///   (establishes the baseline).
  /// - A fill-up flagged [FillUp.odometerWasReset] breaks the series before
  ///   itself: no interval is computed across it. It becomes the new
  ///   series anchor (still no figure of its own).
  /// - A non-positive distance (equal or, defensively, decreasing odometer) or
  ///   a non-positive PREVIOUS (anchor) litres value yields no figure for
  ///   that interval -- so negative mileage, NaN, and infinity are never
  ///   emitted. The current entry's litres never gates its own closing
  ///   interval: it is the fuel for the NEXT interval.
  List<MileageInterval> intervals(List<FillUp> fillUps) {
    final sorted = [...fillUps]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final result = <MileageInterval>[];
    FillUp? anchor; // last fill-up that opened the current pending interval

    for (final f in sorted) {
      // A reset breaks the series before this row is considered.
      if (f.odometerWasReset) {
        anchor = null;
      }

      if (anchor != null) {
        final distance = f.odometerKm - anchor.odometerKm;
        if (distance > 0 && anchor.litres > 0) {
          result.add(
            MileageInterval(
              startOdometerKm: anchor.odometerKm,
              endOdometerKm: f.odometerKm,
              kmPerLitre: distance / anchor.litres,
            ),
          );
        }
        // The current fill-up always re-anchors even when no figure was
        // emitted (e.g. equal odometer): the next interval measures from
        // here.
      }
      anchor = f;
    }

    return result;
  }

  /// The most recent figure, or null if none is computable yet.
  double? latestKmPerLitre(List<FillUp> fillUps) {
    final all = intervals(fillUps);
    return all.isEmpty ? null : all.last.kmPerLitre;
  }

  /// Cumulative average across all valid intervals, or null when there is
  /// no computable interval yet.
  ///
  /// totalDistance / totalConsumedFuel, where each interval contributes
  /// its distance and its consumed fuel (the PREVIOUS fill-up's litres,
  /// recovered as distance / kmPerLitre). Derived from [intervals], so
  /// every series rule applies unchanged: first fill-up anchors only,
  /// resets break the series, non-positive distances and non-positive
  /// previous litres are skipped, and the final fill-up's litres are
  /// excluded (no following distance attributes them yet).
  double? averageKmPerLitre(List<FillUp> fillUps) {
    final all = intervals(fillUps);
    if (all.isEmpty) return null;
    var totalDistance = 0.0;
    var totalFuel = 0.0;
    for (final i in all) {
      final distance = (i.endOdometerKm - i.startOdometerKm).toDouble();
      // kmPerLitre is always > 0 here (guaranteed by intervals()).
      totalDistance += distance;
      totalFuel += distance / i.kmPerLitre;
    }
    if (totalFuel <= 0) return null;
    return totalDistance / totalFuel;
  }
}
