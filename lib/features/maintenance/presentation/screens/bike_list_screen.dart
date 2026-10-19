// Bike list -- shows all persisted bikes with their canonical display name and
// registration number, plus an Add Bike entry point.
//
// If the user has no bikes, main.dart routes directly to Add Bike instead of
// showing this screen. This screen always shows at least one bike.
//
// T-304 defect fix: the main menu lists only available (unsold) bikes as
// active choices. Sold bikes appear in a separate Sold section that keeps
// their history reachable (detail view) without offering them as active
// choices. Do not filter sold bikes out of the input list -- history
// access depends on receiving every bike.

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
    this.onPurchaseDateSaved,
    this.ridesTabBuilder,
    this.fuelTabBuilder,
  });

  final String uid;
  final String? defaultBikeId;
  final List<Bike> bikes;
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  /// T-315 hook: fired after a purchase date is saved, so reminder
  /// schedules re-evaluate. Wired by the composition root.
  final Future<void> Function()? onPurchaseDateSaved;

  /// T-401 hook: builds the Rides tab content per bike. Wired by the
  /// composition root through to BikeDetailScreen.
  final Widget Function(String bikeId)? ridesTabBuilder;

  /// Builds the Fuel tab content per bike. Wired by the composition root
  /// through to BikeDetailScreen, for the same reason as
  /// [ridesTabBuilder].
  final Widget Function(String bikeId)? fuelTabBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = availableBikes(bikes);
    final sold = bikes
        .where((bike) => bike.status == BikeStatus.sold)
        .toList();

    Widget card(Bike bike) {
      final isDefault = bike.bikeId == defaultBikeId;
      return _BikeCard(
        uid: uid,
        bike: bike,
        isDefault: isDefault,
        updateDefaultBikeId: updateDefaultBikeId,
        onPurchaseDateSaved: onPurchaseDateSaved,
        ridesTabBuilder: ridesTabBuilder,
        fuelTabBuilder: fuelTabBuilder,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final bike in active) card(bike),
        if (sold.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4),
            child: Text('Sold'),
          ),
          for (final bike in sold) card(bike),
        ],
      ],
    );
  }
}

class _BikeCard extends ConsumerWidget {
  const _BikeCard({
    required this.uid,
    required this.bike,
    required this.isDefault,
    required this.updateDefaultBikeId,
    this.onPurchaseDateSaved,
    this.ridesTabBuilder,
    this.fuelTabBuilder,
  });

  final String uid;
  final Bike bike;
  final bool isDefault;
  final Future<void> Function(String bikeId) updateDefaultBikeId;
  final Future<void> Function()? onPurchaseDateSaved;
  final Widget Function(String bikeId)? ridesTabBuilder;
  final Widget Function(String bikeId)? fuelTabBuilder;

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
              onPurchaseDateSaved: onPurchaseDateSaved,
              ridesTabBuilder: ridesTabBuilder,
              fuelTabBuilder: fuelTabBuilder,
            ),
          ),
        ),
      ),
    );
  }
}
