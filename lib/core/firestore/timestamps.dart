import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore date reads, kept in the one layer allowed to know about
/// Firestore.
///
/// `core/` is the single exception in the import rule (Tickets.md T-102,
/// acceptance criterion 4), so this is where `Timestamp` gets unwrapped.
/// Domain models call [asDateTime] and stay free of any Firebase
/// dependency.
///
/// Returns null for anything that isn't a date — including an absent
/// field — rather than throwing. That is deliberate: each model has its
/// own policy for a missing date. FillUp refuses the document, because a
/// fabricated timestamp reorders mileage history and invents km/l
/// figures. ServiceRecord falls back to now, because a wrong service
/// date only degrades the time half of one reminder. Deciding here would
/// take that choice away from both.
///
/// A `DateTime` passes through unchanged, so a map a model produced with
/// its own `toFirestore()` can be re-read without a round trip through
/// Firestore. The fill-up round-trip test relies on exactly that.
DateTime? asDateTime(Object? raw) {
  if (raw is DateTime) return raw;
  if (raw is Timestamp) return raw.toDate();
  return null;
}
