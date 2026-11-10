// T-401 Slice 5 — ride history screen.
// 
// Displays completed (finalized) rides for a single bike. No recording
// controls, no start/stop/resume — this is a history-only screen.
// Empty state shows "No Recorded Ride Yet" exactly.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/ride.dart';
import '../providers/ride_providers.dart';

/// History-only Rides tab for Bike Details. Shows completed rides only.
class RidesHistoryScreen extends ConsumerWidget {
  const RidesHistoryScreen({
    super.key,
    required this.bikeId,
    required this.uid,
  });

  final String bikeId;
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ridesAsync = ref.watch(finalizedRidesProvider(bikeId));

    return Padding(
      padding: const EdgeInsets.all(16),
      child: ridesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Could not load ride history.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => ref.invalidate(finalizedRidesProvider(bikeId)),
              child: const Text('Retry'),
            ),
          ],
        ),
        data: (rides) {
          if (rides.isEmpty) {
            return const Center(
              child: Text(
                'No Recorded Ride Yet',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
            );
          }
          return ListView.builder(
            itemCount: rides.length,
            itemBuilder: (context, index) {
              final ride = rides[index];
              return _RideHistoryCard(ride: ride, bikeId: bikeId, uid: uid);
            },
          );
        },
      ),
    );
  }
}

class _RideHistoryCard extends ConsumerWidget {
  const _RideHistoryCard({
    required this.ride,
    required this.bikeId,
    required this.uid,
  });

  final Ride ride;
  final String bikeId;
  final String uid;

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) {
      return '${minutes}m';
    }
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startedAt = ride.startedAt;
    final endedAt = ride.endedAt;
    final distanceKm = ride.distanceKm;
    final pointCount = ride.pointCount;

    // Compute duration from startedAt and endedAt
    int durationMinutes = 0;
    if (endedAt != null) {
      durationMinutes = endedAt.difference(startedAt).inMinutes;
    }

    final hasRoute = (distanceKm ?? 0) > 0 && pointCount > 1;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RideDetailScreen(
                ride: ride,
                bikeId: bikeId,
                uid: uid,
                showRoute: hasRoute,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDate(startedAt),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _formatTime(startedAt),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if ((distanceKm ?? 0) > 0) ...[
                    const Icon(Icons.straighten, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      '${(distanceKm ?? 0).toStringAsFixed(2)} km',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(width: 16),
                  ],
                  const Icon(Icons.timer, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    _formatDuration(durationMinutes),
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
              if (hasRoute) ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(Icons.map, size: 16, color: Colors.blue),
                    SizedBox(width: 4),
                    Text(
                      'Route recorded',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ride detail screen — shows the completed ride with route if available.
class RideDetailScreen extends ConsumerWidget {
  const RideDetailScreen({
    super.key,
    required this.ride,
    required this.bikeId,
    required this.uid,
    required this.showRoute,
  });

  final Ride ride;
  final String bikeId;
  final String uid;
  final bool showRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride Details'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: FutureBuilder<List<RidePoint>>(
        future: ref.read(rideRepositoryProvider).getRidePoints(ride.id),
        builder: (context, pointsSnapshot) {
          if (pointsSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final points = pointsSnapshot.data ?? [];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Completed Ride',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          label: 'Date',
                          value: '${ride.startedAt.day}/${ride.startedAt.month}/${ride.startedAt.year}',
                        ),
                        _InfoRow(
                          label: 'Start Time',
                          value: '${ride.startedAt.hour.toString().padLeft(2, '0')}:${ride.startedAt.minute.toString().padLeft(2, '0')}',
                        ),
                        if (ride.endedAt != null)
                          _InfoRow(
                            label: 'End Time',
                            value: '${ride.endedAt!.hour.toString().padLeft(2, '0')}:${ride.endedAt!.minute.toString().padLeft(2, '0')}',
                          ),
                        _InfoRow(
                          label: 'Duration',
                          value: _formatDuration(
                            ride.endedAt != null
                                ? ride.endedAt!.difference(ride.startedAt).inMinutes
                                : 0,
                          ),
                        ),
                        if (ride.distanceKm != null && ride.distanceKm! > 0)
                          _InfoRow(
                            label: 'Distance',
                            value: '${ride.distanceKm!.toStringAsFixed(2)} km',
                          ),
                        _InfoRow(
                          label: 'GPS Points',
                          value: ride.pointCount.toString(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (showRoute && points.length > 1) ...[
                  const Text(
                    'Route',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Container(
                      height: 200,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.grey[100],
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.map, size: 48, color: Colors.blue),
                            const SizedBox(height: 8),
                            Text(
                              '${points.length} points recorded',
                              style: const TextStyle(fontSize: 14),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Route map display requires map integration',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ] else if (!showRoute) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Icon(Icons.map_outlined, size: 48, color: Colors.grey),
                          const SizedBox(height: 8),
                          const Text(
                            'No route recorded',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'This ride has no GPS track. It may have been recorded with no GPS signal.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) {
      return '${minutes}m';
    }
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}