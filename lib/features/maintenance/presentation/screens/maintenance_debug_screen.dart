import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/maintenance_providers.dart';

/// TEMP-DEBUG SCREEN — not part of Module 3's real UI.
///
/// Exists only to visually verify nextServiceReminderProvider works
/// end-to-end against real Firestore data (bike -> vehicleId ->
/// serviceIntervalRules + serviceRecords -> computed reminder), since
/// the real Module 3 UI is the teammate's territory per the project's
/// role split ("Teammate: all UI and all data creation").
///
/// Delete this file (and its wiring in main.dart) once that's
/// confirmed working, or once real UI work starts on Module 3.
class MaintenanceDebugScreen extends ConsumerStatefulWidget {
  const MaintenanceDebugScreen({super.key});

  @override
  ConsumerState<MaintenanceDebugScreen> createState() =>
      _MaintenanceDebugScreenState();
}

class _MaintenanceDebugScreenState
    extends ConsumerState<MaintenanceDebugScreen> {
  final _bikeIdController = TextEditingController();
  String? _submittedBikeId;

  @override
  void dispose() {
    _bikeIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('[TEMP DEBUG] Reminders')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Paste the Firestore document ID of a bike under '
              'users/{yourUid}/bikes/{bikeId} — check the Firestore '
              'console if unsure.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bikeIdController,
              decoration: const InputDecoration(
                labelText: 'bikeId',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _submit,
              child: const Text('Load reminder'),
            ),
            const SizedBox(height: 24),
            if (_submittedBikeId != null)
              _ReminderResult(bikeId: _submittedBikeId!),
          ],
        ),
      ),
    );
  }

  void _submit() {
    final id = _bikeIdController.text.trim();
    if (id.isEmpty) return;
    setState(() => _submittedBikeId = id);
  }
}

class _ReminderResult extends ConsumerWidget {
  const _ReminderResult({required this.bikeId});

  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminderAsync = ref.watch(nextServiceReminderProvider(bikeId));

    return reminderAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Card(
        color: Colors.red.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Error: $err', style: const TextStyle(color: Colors.red)),
        ),
      ),
      data: (reminder) {
        if (reminder == null) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No upcoming service found — either every '
                'scheduled service is done, or the schedule is empty.',
              ),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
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
                  (item) => Text(
                    '  • ${item.item} (${item.action}'
                    '${item.itemType != null ? ', itemType: ${item.itemType}' : ''})',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
