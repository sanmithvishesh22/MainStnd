// T-110 Phase 2 -- what is on the device and not yet backed up.
//
// Its own file, with no Drift import, so the sign-out guard can name the type
// without the domain layer importing the database. `AppDatabase.dirtyRiderData`
// produces it; the guard consumes it; neither knows the other.

/// Counts of rider-owned rows that have not been confirmed backed up.
///
/// Counts rather than a bool because the refusal has to name what is at risk
/// (Tickets.md T-110 criterion 2, Phases.md v2.7). The wording is the caller's
/// business; this type only reports the facts.
class RiderDirtyState {
  const RiderDirtyState({
    required this.unresolvedCaptures,
    required this.pendingFillUps,
    required this.queuedWrites,
    this.unresolvedConflicts = 0,
    this.pendingRides = 0,
  });

  /// Captures still unmatched to the catalogue. A resolved capture is ordinary
  /// rider data and is not counted here.
  final int unresolvedCaptures;

  /// Fill-ups whose row has never been confirmed written to Firestore.
  final int pendingFillUps;

  /// Rides whose row has never been confirmed written to Firestore
  /// (T-401). Defaults to 0 so existing constructions keep compiling;
  /// the database always passes the real count.
  final int pendingRides;

  /// Outbound queue entries for this rider. Both retrying and terminally
  /// failed entries count: a successful push deletes the entry, so any
  /// surviving row is an unbacked-up write.
  final int queuedWrites;

  /// Preserved losing edits not yet recovered by the rider (T-301 Slice 3).
  /// Defaults to 0 so existing constructions keep compiling; the database
  /// always passes the real count.
  final int unresolvedConflicts;

  bool get isDirty =>
      unresolvedCaptures > 0 ||
      pendingFillUps > 0 ||
      pendingRides > 0 ||
      queuedWrites > 0 ||
      unresolvedConflicts > 0;
}
