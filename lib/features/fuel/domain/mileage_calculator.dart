import 'models/fill_up.dart';

/// One full-tank-to-full-tank mileage figure: the distance covered between two
/// consecutive full-tank fill-ups in the same odometer series, divided by the
/// litres added at the second (which refilled exactly that distance's fuel).
class MileageInterval {
  const MileageInterval({
    required this.startOdometerKm,
    required this.endOdometerKm,
    required this.kmPerLitre,
  });

  /// Odometer at the starting full tank (the anchor).
  final int startOdometerKm;

  /// Odometer at the ending full tank.
  final int endOdometerKm;

  /// Fuel efficiency for this interval, km per litre.
  final double kmPerLitre;
}

/// Computes fuel efficiency by the full-tank-to-full-tank method (T-202).
///
/// Pure domain logic: plain [FillUp]s in, plain results out. No Drift,
/// Firestore, repository, persistence, or network. Mileage is always
/// computed, never stored.
class MileageCalculator {
  const MileageCalculator();

  /// Every full-to-full interval, in chronological order. Empty when there is
  /// no computable interval yet (e.g. only one fill-up, or only partials).
  ///
  /// Rules (T-202):
  /// - Only full tanks anchor and close an interval; partials are excluded.
  /// - The first full tank of a series yields no figure -- it only anchors.
  /// - A fill-up flagged [FillUp.odometerWasReset] breaks the series before
  ///   itself: no interval is computed across it. If it is a full tank it
  ///   becomes the new series anchor (still no figure of its own).
  /// - A non-positive distance (equal or, defensively, decreasing odometer) or
  ///   a non-positive litres value yields no figure for that interval -- so
  ///   negative mileage, NaN, and infinity are never emitted.
  List<MileageInterval> intervals(List<FillUp> fillUps) {
    final sorted = [...fillUps]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final result = <MileageInterval>[];
    FillUp? anchor; // last full tank that opened the current pending interval

    for (final f in sorted) {
      // A reset breaks the series before this row is considered.
      if (f.odometerWasReset) {
        anchor = null;
      }

      // Partials never anchor and never close an interval.
      if (!f.isFullTank) continue;

      if (anchor != null) {
        final distance = f.odometerKm - anchor.odometerKm;
        if (distance > 0 && f.litres > 0) {
          result.add(
            MileageInterval(
              startOdometerKm: anchor.odometerKm,
              endOdometerKm: f.odometerKm,
              kmPerLitre: distance / f.litres,
            ),
          );
        }
        // A full tank always re-anchors even when no figure was emitted
        // (e.g. equal odometer): the next interval measures from here.
      }
      anchor = f;
    }

    return result;
  }

  /// The most recent full-to-full figure, or null if none is computable yet.
  double? latestKmPerLitre(List<FillUp> fillUps) {
    final all = intervals(fillUps);
    return all.isEmpty ? null : all.last.kmPerLitre;
  }
}
