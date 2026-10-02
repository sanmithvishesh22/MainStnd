// T-302 Slice 1 — fresh-device restore orchestration (T-302 D1–D6).
//
// Orchestrates EXISTING mechanisms in a fixed order; duplicates nothing:
// reference hydration via ReferenceDataHydrator, FillUp history via
// FillUpPullCoordinator (per bike, so progress is per-bike), bike
// discovery via the Firestore-backed bike seam (no local Bike table,
// T-302 D1). Watermark resume, LWW, conflict preservation, and session
// guards all stay inside the reused pull path.
//
// State is published as [RestoreState] snapshots through ChangeNotifier
// (the established SyncTrigger pattern), so the Slice 2 UI can observe
// without a new state-management concept.

// ignore_for_file: prefer_initializing_formals
// (Named public params onto private seams; same reason as
// vehicle_resolution_service.dart.)

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/bikes/bike_repository.dart';
import '../../../core/sync/reference_data_hydrator.dart';
import '../domain/models/restore_state.dart';
import 'fill_up_pull_coordinator.dart';

/// Deterministic restore order: reference catalog, then bike discovery,
/// then per-bike history in sorted bikeId order.
class RestoreCoordinator extends ChangeNotifier {
  RestoreCoordinator({
    required ReferenceDataHydrator hydrator,
    required FillUpPullCoordinator pullCoordinator,
    required Future<List<Bike>> Function(String uid) snapshotBikes,
    required Future<bool> Function() isReferencePresent,
    required String? Function() currentUid,
    this.discoveryTimeout = const Duration(seconds: 15),
    this.pullServiceBike,
    this.pullDocumentBike,
  }) : _hydrator = hydrator,
       _pullCoordinator = pullCoordinator,
       _snapshotBikes = snapshotBikes,
       _isReferencePresent = isReferencePresent,
       _currentUid = currentUid;

  final ReferenceDataHydrator _hydrator;
  final FillUpPullCoordinator _pullCoordinator;
  final Future<List<Bike>> Function(String uid) _snapshotBikes;
  final Future<bool> Function() _isReferencePresent;
  final String? Function() _currentUid;

  /// Optional per-bike service-history pull (T-305). A plain function
  /// seam — like the SyncWriter typedef — so the composition root can
  /// supply the maintenance pull without this fuel-owned file importing
  /// another feature. Null keeps the historical fill-ups-only restore.
  final Future<void> Function(String uid, String bikeId)? pullServiceBike;

  /// Optional per-bike document pull (T-311). Same seam shape and
  /// contract as [pullServiceBike].
  final Future<void> Function(String uid, String bikeId)? pullDocumentBike;

  /// Bound on the server-confirmed bike discovery read (T-302 Slice 5
  /// fix). Same 15 s precedent as the pull path's queryTimeout: expiry
  /// surfaces as failure (retryable), never as completedEmpty. Owned here
  /// — rather than inside the repository or the wiring closure — so the
  /// bound is part of the run contract tests can pin.
  final Duration discoveryTimeout;

  RestoreState _state = RestoreState.initial;
  RestoreState get state => _state;

  /// The in-flight run, if any. Overlapping starts join it rather than
  /// running a second restore (same keyed-Future pattern as pull D5).
  Future<void>? _inFlight;

  /// Runs the full restore sequence for [uid]. Safe to call repeatedly:
  /// every stage is idempotent (hydrator upserts, pull resumes from
  /// durable watermarks), so re-entry after kill or failure continues
  /// rather than restarting. Throws nothing — failure lands in
  /// [RestoreState.error] with status [RestoreStatus.failed].
  Future<void> start(String uid) {
    return _inFlight ??= _run(uid).whenComplete(() {
      _inFlight = null;
    });
  }

  void _emit(RestoreState state) {
    _state = state;
    notifyListeners();
  }

  Future<void> _run(String uid) async {
    try {
      // Stage 1 — reference catalog. The hydrator itself swallows network
      // failures by design (T-102), so success is verified by state: a
      // fresh device with no catalog after refresh cannot proceed.
      _emit(
        const RestoreState(
          status: RestoreStatus.restoring,
          stage: RestoreStage.reference,
        ),
      );
      await _hydrator.refresh();
      if (!await _isReferencePresent()) {
        return _fail('reference catalog unavailable after refresh');
      }

      // Stage 2 — server-confirmed bike snapshot, bounded. The bound is
      // the offline backstop: an unreachable server fails the run instead
      // of ever resolving into an empty snapshot (T-302 Slice 5 fix).
      _emit(
        const RestoreState(
          status: RestoreStatus.restoring,
          stage: RestoreStage.bikes,
        ),
      );
      _requireUid(uid);
      final bikes = await _snapshotBikes(uid).timeout(discoveryTimeout);
      // Sorted so progress cannot shift under a reordering discovery.
      final bikeIds = bikes.map((b) => b.bikeId).toList()..sort();
      _requireUid(uid);

      if (bikeIds.isEmpty) {
        // Server-confirmed empty account — the only empty state that may
        // render first-bike UI (T-302 D6.7). Unconfirmed emptiness can
        // never reach here: the seam throws and the bound fails instead.
        _emit(
          RestoreState(
            status: RestoreStatus.completedEmpty,
            completedBikes: const [],
            totalBikes: 0,
          ),
        );
        return;
      }

      // Stage 3 — per-bike history through the existing pull path.
      final completed = <String>[];
      for (final bikeId in bikeIds) {
        _requireUid(uid);
        _emit(
          RestoreState(
            status: RestoreStatus.restoring,
            stage: RestoreStage.fillUps,
            currentBikeId: bikeId,
            completedBikes: List.of(completed),
            totalBikes: bikeIds.length,
          ),
        );
        await _pullCoordinator.pullBike(uid, bikeId);
        // Re-check AFTER the pull: pullBike returns silently (not throws)
        // when the session changes mid-bike (T-301 trigger semantics, which
        // this orchestrator must not alter), so without this check a bike
        // whose remaining pages were dropped would be recorded as fully
        // restored. The throw below keeps it out of completedBikes; the
        // committed prefix stays under its durable watermark for resume.
        _requireUid(uid);
        // Optional service-history leg (T-305): same per-bike pull
        // contract, same uid re-checks. Absent when unwired.
        final pullServices = pullServiceBike;
        if (pullServices != null) {
          await pullServices(uid, bikeId);
          _requireUid(uid);
        }
        // Optional document leg (T-311): same contract again.
        final pullDocuments = pullDocumentBike;
        if (pullDocuments != null) {
          await pullDocuments(uid, bikeId);
          _requireUid(uid);
        }
        completed.add(bikeId);
      }

      // Completion is verified, not assumed: a UID change at any point
      // (including between the last bike and here) fails the run rather
      // than marking another rider restored.
      _requireUid(uid);
      _emit(
        RestoreState(
          status: RestoreStatus.completed,
          completedBikes: completed,
          totalBikes: bikeIds.length,
        ),
      );
    } catch (e) {
      // Never silent: malformed data, network, and session failures all
      // surface here with watermarks exactly where committed work left
      // them, so retry resumes rather than restarting.
      if (_state.status != RestoreStatus.failed) {
        _fail('$e');
      }
    }
  }

  void _fail(String message) {
    _emit(
      RestoreState(
        status: RestoreStatus.failed,
        stage: _state.stage,
        completedBikes: List.of(_state.completedBikes),
        totalBikes: _state.totalBikes,
        error: message,
      ),
    );
  }

  /// Throws when the session no longer belongs to the run's uid.
  void _requireUid(String uid) {
    if (_currentUid() != uid) {
      throw StateError('session changed during restore');
    }
  }
}
