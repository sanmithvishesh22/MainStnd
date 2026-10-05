// Fill-up history for a single bike.
//
// Shows ALL fill-ups belonging ONLY to [bikeId], read through the existing
// per-bike query ([FillUpRepository.readByBike], timestamp ascending — the
// same ordering convention as every other fill-up read path). The active
// bike is resolved by the caller (dashboard); this screen never selects,
// switches, or queries across bikes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/fill_up.dart';
import '../providers/fuel_providers.dart';

class FillUpHistoryScreen extends ConsumerStatefulWidget {
  const FillUpHistoryScreen({
    super.key,
    required this.uid,
    required this.bikeId,
  });

  /// Owner uid, carried for parity with [FillUpEntryScreen]. Not used for
  /// querying: reads are bike-scoped, never user-scoped.
  final String uid;

  /// The active/default bike whose history is shown. Every displayed
  /// fill-up belongs to this bike.
  final String bikeId;

  @override
  ConsumerState<FillUpHistoryScreen> createState() =>
      _FillUpHistoryScreenState();
}

class _FillUpHistoryScreenState extends ConsumerState<FillUpHistoryScreen> {
  late final Future<List<FillUp>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref
        .read(fillUpRepositoryProvider)
        .readByBike(widget.bikeId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fill-up History')),
      body: FutureBuilder<List<FillUp>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load fill-ups.\n${snapshot.error}'),
            );
          }
          final fillUps = snapshot.data ?? const <FillUp>[];
          if (fillUps.isEmpty) {
            return const Center(
              child: Text('No fill-ups yet for this bike.'),
            );
          }
          return ListView.builder(
            itemCount: fillUps.length,
            itemBuilder: (context, index) {
              final fillUp = fillUps[index];
              final local = fillUp.timestamp.toLocal();
              return ListTile(
                leading: Icon(
                  Icons.local_gas_station,
                  color: fillUp.isFullTank
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey,
                ),
                title: Text(
                  '${local.day}/${local.month}/${local.year} - '
                  '${fillUp.litres.toStringAsFixed(2)} L @ '
                  '${fillUp.odometerKm} km',
                ),
                subtitle: Text(
                  fillUp.isFullTank ? 'Full tank' : 'Partial',
                ),
                trailing: fillUp.costInr != null
                    ? Text('Rs ${fillUp.costInr}')
                    : null,
              );
            },
          );
        },
      ),
    );
  }
}
