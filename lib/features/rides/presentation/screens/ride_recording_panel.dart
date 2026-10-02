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
import '../../data/ride_repository.dart';
import '../providers/ride_providers.dart';

/// Manual recording controls for one bike's Rides tab.
class RideRecordingPanel extends ConsumerStatefulWidget {
  const RideRecordingPanel({super.key, required this.bikeId});

  /// The bike whose tab hosts this panel. Recording itself is
  /// rider-wide (one phone, one GPS stream); when another bike is
  /// recording the panel says so and still offers Stop.
  final String bikeId;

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
      await ref.read(rideRecorderProvider).stopRecording(rideId);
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

  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activeRideProvider);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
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
              if (active == null) {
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
