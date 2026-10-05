// T-401 Slice 4 — manual ride recording panel.
//
// Replaces the "Rides / Coming soon" placeholder inside the bike
// detail Rides tab (wired by the composition root, which owns all
// cross-feature construction). Deliberately minimal: Start ride,
// recording indicator, Stop ride, truthful errors. No map, no live
// speed/distance/timer, no replay — those are explicitly out.
//
// State is derived per build from [activeRideProvider] (the database
// via the repository). The only local fields are the in-flight action
// flag and the last error string — the same shape as the purchase-date
// row and the service entry screen — so the panel can never disagree
// with the database about whether a ride is recording.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ride_recorder.dart';
import '../../data/battery_exemption.dart';
import '../../data/ride_repository.dart';
import '../providers/ride_providers.dart';

/// Manual recording controls for one bike's Rides tab.
class RideRecordingPanel extends ConsumerStatefulWidget {
  const RideRecordingPanel({super.key, required this.bikeId, required this.uid});

  /// The bike whose tab hosts this panel. Recording itself is
  /// rider-wide (one phone, one GPS stream); when another bike is
  /// recording the panel says so and still offers Stop.
  final String bikeId;

  /// The signed-in rider's uid, passed down from the composition root
  /// (T-111 shape): finalization enqueues the T-403 ride push scoped
  /// to this owner.
  final String uid;

  @override
  ConsumerState<RideRecordingPanel> createState() =>
      _RideRecordingPanelState();
}

class _RideRecordingPanelState extends ConsumerState<RideRecordingPanel> {
  bool _busy = false;
  String? _error;

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(rideRecorderProvider)
          .startRecording(bikeId: widget.bikeId);
      ref.invalidate(activeRideProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride recording started.')),
      );
    } on PrerequisiteFailure catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } on RideAlreadyRecordingException {
      ref.invalidate(activeRideProvider);
      if (mounted) {
        setState(() => _error = 'A ride is already recording.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not start recording. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop(String rideId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(rideRecorderProvider)
          .stopRecording(rideId, ownerUid: widget.uid);
      ref.invalidate(activeRideProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride recording stopped.')),
      );
    } catch (_) {
      // No silent finalize claim: re-derive the truth below and say so.
      ref.invalidate(activeRideProvider);
      if (mounted) {
        setState(
          () => _error = 'Could not stop recording. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resume(String rideId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(rideRecorderProvider).resumeRecording(rideId);
      ref.invalidate(activeRideProvider);
      ref.invalidate(interruptedRidesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride recording resumed.')),
      );
    } on PrerequisiteFailure catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } on RideAlreadyRecordingException {
      if (mounted) {
        setState(() => _error = 'A ride is already recording.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not resume recording. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finalise(String rideId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(rideRecorderProvider)
          .finalizeRecording(rideId, ownerUid: widget.uid);
      ref.invalidate(activeRideProvider);
      ref.invalidate(interruptedRidesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Interrupted ride finalised.')),
      );
    } catch (_) {
      // No silent finalize claim: re-derive the truth below and say so.
      ref.invalidate(activeRideProvider);
      ref.invalidate(interruptedRidesProvider);
      if (mounted) {
        setState(
          () => _error = 'Could not finalise the ride. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discard(String rideId) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(rideRecorderProvider).discardRecording(rideId);
      ref.invalidate(activeRideProvider);
      ref.invalidate(interruptedRidesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Interrupted ride discarded.')),
      );
    } catch (_) {
      ref.invalidate(activeRideProvider);
      ref.invalidate(interruptedRidesProvider);
      if (mounted) {
        setState(
          () => _error = 'Could not discard the ride. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activeRideProvider);
    final interruptedAsync = ref.watch(interruptedRidesProvider);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _ExemptionAdvisory(),
          activeAsync.when(
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (err, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Could not load recording state. Please try again.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.red),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => ref.invalidate(activeRideProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
            data: (active) {
              if (active != null) {
                final here = active.bikeId == widget.bikeId;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      here
                          ? 'Recording this bike…\nKeep the app installed; recording continues in the background.'
                          : 'Recording another bike…\nOnly one ride records at a time.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _busy ? null : () => _stop(active.id),
                      child: _busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Stop ride'),
                    ),
                  ],
                );
              }
              return interruptedAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Could not load recording state. Please try again.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.red),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () =>
                          ref.invalidate(interruptedRidesProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
                data: (interrupted) {
                  if (interrupted.isEmpty) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'No ride recording.\nStart a ride to record your route in the background.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _busy ? null : _start,
                          child: _busy
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Start ride'),
                        ),
                      ],
                    );
                  }
                  // T-402: an interrupted ride waits on the rider's
                  // explicit choice — resume, finalise, or discard.
                  // Never automatic, never a second silent start.
                  final pending = interrupted.first;
                  final here = pending.bikeId == widget.bikeId;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        here
                            ? 'Ride interrupted.\n${pending.pointCount} points kept — choose what to do.'
                            : 'A ride on another bike was interrupted.\n${pending.pointCount} points kept — choose what to do.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _busy ? null : () => _resume(pending.id),
                        child: const Text('Resume ride'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _busy ? null : () => _finalise(pending.id),
                        child: const Text('Finalise ride'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy ? null : () => _discard(pending.id),
                        child: const Text('Discard'),
                      ),
                    ],
                  );
                },
              );
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// T-407 OEM battery-exemption advisory.
///
/// Shown only when the OS reports the app is NOT exempt: honest,
/// actionable guidance with a best-effort jump to Settings. Never
/// blocks recording (that is the deliberate PrerequisiteFailure
/// contract) and never shows on loading/error — an unreadable state
/// is not a claim either way.
class _ExemptionAdvisory extends ConsumerWidget {
  const _ExemptionAdvisory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grantedAsync = ref.watch(batteryExemptionGrantedProvider);
    final granted = grantedAsync.valueOrNull;
    if (granted != false) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            batteryExemptionTitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            batteryExemptionBody,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              // Best-effort at both layers: the probe swallows
              // internally, and this catch holds if any future probe
              // throws — a dead intent never breaks the panel.
              try {
                await ref
                    .read(batteryExemptionProbeProvider)
                    .openExemptionSettings();
              } catch (_) {}
            },
            child: const Text(batteryExemptionAction),
          ),
        ],
      ),
    );
  }
}
