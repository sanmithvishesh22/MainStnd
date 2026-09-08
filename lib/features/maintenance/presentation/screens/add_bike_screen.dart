// Add Bike -- two-stage flow backed by the existing T-104 resolver.
//
// Stage 1: vehicle identification (brand, model, variant, year, displacement).
// Stage 2: registration + odometer (shown only after T-104 resolves).
//
// The maintenance feature never imports auth. The uid and the
// defaultBikeId-update callback arrive from main.dart (composition root),
// following the T-111 / T-110 pattern.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/vehicle_resolver.dart';
import '../providers/maintenance_providers.dart';

class AddBikeScreen extends ConsumerStatefulWidget {
  const AddBikeScreen({
    super.key,
    required this.uid,
    required this.onBikeAdded,
    required this.updateDefaultBikeId,
  });

  final String uid;

  /// Called after a bike is successfully added so the caller can pop or
  /// refresh. Receives the new bikeId.
  final void Function(String bikeId) onBikeAdded;

  /// Composition-root callback -- calls UserProfileRepository without
  /// maintenance importing auth.
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  @override
  ConsumerState<AddBikeScreen> createState() => _AddBikeScreenState();
}

class _AddBikeScreenState extends ConsumerState<AddBikeScreen> {
  // Stage 1 controllers
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _variant = TextEditingController();
  final _year = TextEditingController();
  final _displacement = TextEditingController();
  bool _dontKnowDisplacement = false;

  // Stage 2 controllers
  final _registration = TextEditingController();
  final _odometer = TextEditingController();

  // State
  bool _busy = false;
  String? _error;
  String? _resolvedVehicleId;
  bool _stage2 = false;

  @override
  void initState() {
    super.initState();
    _year.text = DateTime.now().year.toString();
  }

  @override
  void dispose() {
    _brand.dispose();
    _model.dispose();
    _variant.dispose();
    _year.dispose();
    _displacement.dispose();
    _registration.dispose();
    _odometer.dispose();
    super.dispose();
  }

  double? _parsedDisplacement() {
    if (_dontKnowDisplacement) return null;
    final text = _displacement.text.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text) ?? 0;
  }

  Future<void> _resolve() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final outcome = await ref
          .read(vehicleResolutionServiceProvider)
          .resolveAndCapture(
            VehicleQuery(
              brand: _brand.text,
              model: _model.text,
              variant: _variant.text,
              selectedYear: int.tryParse(_year.text.trim()) ?? -1,
              selectedDisplacement: _parsedDisplacement(),
            ),
          );
      if (!mounted) return;

      if (outcome.resolution.isResolved) {
        setState(() {
          _resolvedVehicleId = outcome.resolution.vehicleId!;
          _stage2 = true;
        });
      } else if (outcome.resolution.isUnresolved) {
        setState(() {
          _error = 'We couldn\'t identify your bike.\n'
              'Please check the bike details and try again.';
        });
      } else {
        // dataIntegrityFailure
        setState(() {
          _error = 'We couldn\'t safely identify your bike.\n'
              'Please try again later.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'We couldn\'t safely identify your bike.\n'
          'Please try again later.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createBike() async {
    final registration = _registration.text.trim();
    final odometer = int.tryParse(_odometer.text.trim());
    if (registration.isEmpty) {
      setState(() => _error = 'Registration number is required.');
      return;
    }
    if (odometer == null || odometer < 0) {
      setState(() => _error = 'Enter a valid odometer reading (0 or above).');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    String? bikeId;
    try {
      bikeId = await ref.read(bikeRepositoryProvider).create(
        uid: widget.uid,
        vehicleId: _resolvedVehicleId!,
        currentOdometer: odometer,
        registrationNumber: registration,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'We couldn\'t add your bike. Please try again.';
      });
      return;
    }

    // Bike created. Now update defaultBikeId.
    try {
      await widget.updateDefaultBikeId(bikeId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Bike was added, but we couldn\'t set it as your '
            'default bike.';
      });
      // Do NOT delete the bike. The partial state is intentional.
      widget.onBikeAdded(bikeId);
      return;
    }

    if (!mounted) return;
    setState(() => _busy = false);

    // Both succeeded.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bike added')),
    );
    widget.onBikeAdded(bikeId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Bike')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _stage2 ? _buildStage2() : _buildStage1(),
      ),
    );
  }

  Widget _buildStage1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Identify your bike',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _brand,
          decoration: const InputDecoration(
            labelText: 'Brand',
            hintText: 'e.g. KTM',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _model,
          decoration: const InputDecoration(
            labelText: 'Model',
            hintText: 'e.g. 390 Duke',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _variant,
          decoration: const InputDecoration(
            labelText: 'Variant',
            hintText: 'e.g. Standard (leave blank for Standard)',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _year,
          decoration: const InputDecoration(
            labelText: 'Year',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _displacement,
          enabled: !_dontKnowDisplacement,
          decoration: const InputDecoration(
            labelText: 'Engine displacement (cc)',
            hintText: 'e.g. 398.63',
            border: OutlineInputBorder(),
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Checkbox(
              value: _dontKnowDisplacement,
              onChanged: (v) => setState(() {
                _dontKnowDisplacement = v ?? false;
                if (_dontKnowDisplacement) _displacement.clear();
              }),
            ),
            const Text('I don\'t know'),
          ],
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ),
        ElevatedButton(
          onPressed: _busy ? null : _resolve,
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Identify Bike'),
        ),
      ],
    );
  }

  Widget _buildStage2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Bike identified — enter remaining details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _registration,
          decoration: const InputDecoration(
            labelText: 'Registration number',
            hintText: 'e.g. KA02LN1123',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.characters,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _odometer,
          decoration: const InputDecoration(
            labelText: 'Current odometer (km)',
            hintText: 'e.g. 5000',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ),
        ElevatedButton(
          onPressed: _busy ? null : _createBike,
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Add Bike'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                    _stage2 = false;
                    _resolvedVehicleId = null;
                    _error = null;
                  }),
          child: const Text('Back to bike identification'),
        ),
      ],
    );
  }
}
