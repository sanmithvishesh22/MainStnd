// Bike detail -- the four-tab view opened when a bike is selected from the list.
//
// Service reuses the existing reminder chain (nextServiceReminderProvider).
// Warranty, Rides, and Fuel are truthful placeholders -- no fake data.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/maintenance_providers.dart';

class BikeDetailScreen extends StatelessWidget {
  const BikeDetailScreen({
    super.key,
    required this.uid,
    required this.bikeId,
    required this.bikeName,
  });

  final String uid;
  final String bikeId;
  final String bikeName;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(bikeName),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Service'),
              Tab(text: 'Warranty'),
              Tab(text: 'Rides'),
              Tab(text: 'Fuel'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ServiceTab(uid: uid, bikeId: bikeId),
            const _PlaceholderTab(feature: 'Warranty'),
            const _PlaceholderTab(feature: 'Rides'),
            const _PlaceholderTab(feature: 'Fuel'),
          ],
        ),
      ),
    );
  }
}

/// Service tab -- reuses the existing nextServiceReminderProvider chain.
class _ServiceTab extends ConsumerWidget {
  const _ServiceTab({required this.uid, required this.bikeId});

  final String uid;
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminderAsync = ref.watch(
      nextServiceReminderProvider((uid: uid, bikeId: bikeId)),
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: reminderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Could not load service data.\n$err',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red),
          ),
        ),
        data: (reminder) {
          if (reminder == null) {
            return const Center(
              child: Text(
                'No upcoming service found.\n\n'
                'Either every scheduled service is done, the schedule '
                'is empty, or a purchase date has not been set for '
                'this bike yet.',
                textAlign: TextAlign.center,
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reminder.scheduleEntry.serviceLabel,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text('Service #${reminder.scheduleEntry.serviceNumber}'),
              Text('Urgency: ${reminder.urgency.name}'),
              Text('Trigger: ${reminder.triggerReason.name}'),
              if (reminder.kmRemaining != null)
                Text('Km remaining: ${reminder.kmRemaining}'),
              if (reminder.daysRemaining != null)
                Text('Days remaining: ${reminder.daysRemaining}'),
              const Divider(height: 24),
              Text(
                'Maintenance items:',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              ...reminder.scheduleEntry.maintenanceItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '  • ${item.item} (${item.action}'
                    '${item.itemType != null ? ', ${item.itemType}' : ''})',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Truthful placeholder for features not yet implemented.
class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({required this.feature});

  final String feature;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '$feature\nComing soon.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }
}
