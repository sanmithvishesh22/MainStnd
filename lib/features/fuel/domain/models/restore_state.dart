// T-302 Slice 1 — fresh-device restore state (T-302 D4, D6).
//
// Plain immutable value: the orchestrator publishes snapshots of this,
// and the Slice 2 UI will render it. No percentages are fabricated —
// progress names stages and completed bikes only.

/// Ordered restore stages. Reference data first (display names resolve
/// against the catalog), then bike discovery, then per-bike history.
enum RestoreStage { reference, bikes, fillUps }

/// Lifecycle of one restore run. `completedEmpty` means the run finished
/// and the account genuinely owns no bikes — the only empty state that
/// may render the first-bike UI. `failed` always carries [RestoreState.error].
enum RestoreStatus { notStarted, restoring, completed, completedEmpty, failed }

class RestoreState {
  const RestoreState({
    this.status = RestoreStatus.notStarted,
    this.stage,
    this.currentBikeId,
    this.completedBikes = const [],
    this.totalBikes,
    this.error,
  });

  /// The state before any run.
  static const initial = RestoreState();

  final RestoreStatus status;
  final RestoreStage? stage;
  final String? currentBikeId;

  /// Bike ids whose history fully restored, in completion order.
  final List<String> completedBikes;

  /// Bikes discovered for this run, once the bikes stage completes.
  final int? totalBikes;

  /// Non-null if and only if [status] is [RestoreStatus.failed].
  final String? error;

  /// True once the run reached a terminal successful state.
  bool get isComplete =>
      status == RestoreStatus.completed ||
      status == RestoreStatus.completedEmpty;

  /// Sentinel-based copyWith: nullable fields ([currentBikeId],
  /// [totalBikes], [error]) sometimes need explicit nulling (e.g. clearing
  /// the current bike on completion), which plain `?? this.x` cannot
  /// express. Pass the `_keep` default to leave a field untouched.
  static const Object _keep = Object();

  RestoreState copyWith({
    RestoreStatus? status,
    RestoreStage? stage,
    Object? currentBikeId = _keep,
    List<String>? completedBikes,
    Object? totalBikes = _keep,
    Object? error = _keep,
  }) {
    return RestoreState(
      status: status ?? this.status,
      stage: stage ?? this.stage,
      currentBikeId: currentBikeId == _keep
          ? this.currentBikeId
          : currentBikeId as String?,
      completedBikes: completedBikes ?? this.completedBikes,
      totalBikes: totalBikes == _keep ? this.totalBikes : totalBikes as int?,
      error: error == _keep ? this.error : error as String?,
    );
  }
}
