// Bike list -- shows all persisted bikes with their canonical display name and
// registration number, plus an Add Bike entry point.
//
// If the user has no bikes, main.dart routes directly to Add Bike instead of
// showing this screen. This screen always shows at least one bike.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/bikes/bike_repository.dart';
import '../providers/maintenance_providers.dart';
import 'bike_detail_screen.dart';

class BikeListScreen extends ConsumerWidget {
  const BikeListScreen({
    super.key,
    required this.uid,
    required this.defaultBikeId,
    required this.bikes,
    required this.updateDefaultBikeId,
  });

  final String uid;
  final String? defaultBikeId;
  final List<Bike> bikes;
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: bikes.length,
      itemBuilder: (context, index) {
        final bike = bikes[index];
        final isDefault = bike.bikeId == defaultBikeId;
        return _BikeCard(
          uid: uid,
          bike: bike,
          isDefault: isDefault,
          updateDefaultBikeId: updateDefaultBikeId,
        );
      },
    );
  }
}

class _BikeCard extends ConsumerWidget {
  const _BikeCard({
    required this.uid,
    required this.bike,
    required this.isDefault,
    required this.updateDefaultBikeId,
  });

  final String uid;
  final Bike bike;
  final bool isDefault;
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayNameAsync = ref.watch(
      vehicleDisplayNameProvider(bike.vehicleId),
    );

    final String canonicalName = displayNameAsync.when(
      data: (name) => name ?? bike.vehicleId,
      loading: () => '...',
      error: (_, _) => bike.vehicleId,
    );

    final registration = bike.registrationNumber ?? '';
    final displayText = registration.isNotEmpty
        ? '$canonicalName - $registration'
        : canonicalName;

    return Card(
      child: ListTile(
        title: Text(displayText),
        // Sold state is truthful display (T-304 D6): a sold bike that is
        // transiently still the default shows Sold, not Default.
        subtitle: bike.status == BikeStatus.sold
            ? const Text('Sold')
            : isDefault
                ? const Text('Default')
                : null,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BikeDetailScreen(
              uid: uid,
              bikeId: bike.bikeId,
              bikeName: displayText,
            ),
          ),
        ),
      ),
    );
  }
}
