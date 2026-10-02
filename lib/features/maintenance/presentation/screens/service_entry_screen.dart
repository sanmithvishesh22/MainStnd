// T-305 — service-record creation screen.
//
// Minimal production flow: service type, odometer, date, optional cost /
// service number / workshop / notes / scheduled-vs-repair, plus the
// maintenance items done (checked against the bike's reference schedule
// so written identifiers match the reference rules). Saves through the
// local-first ServiceRecordRepository: readable immediately, queued for
// sync, no network required. Mirrors FillUpEntryScreen deliberately:
// validate → repo.create → snackbar → pop, friendly errors only.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/service_record_repository.dart';
import '../../domain/models/service_record.dart';
import '../providers/maintenance_providers.dart';

class ServiceEntryScreen extends ConsumerStatefulWidget {
  const ServiceEntryScreen({
    super.key,
    required this.uid,
    required this.bikeId,
  });

  final String uid;
  final String bikeId;

  @override
  ConsumerState<ServiceEntryScreen> createState() =>
      _ServiceEntryScreenState();
}

class _ServiceEntryScreenState extends ConsumerState<ServiceEntryScreen> {
  final _serviceType = TextEditingController();
  final _odometer = TextEditingController();
  final _cost = TextEditingController();
  final _serviceNumber = TextEditingController();
  final _workshop = TextEditingController();
  final _notes = TextEditingController();
  DateTime _serviceDate = DateTime.now();
  bool? _isScheduledRepair;
  final _checkedItems = <String>{};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _serviceType.dispose();
    _odometer.dispose();
    _cost.dispose();
    _serviceNumber.dispose();
    _workshop.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// All maintenance items across the bike's reference schedule, keyed
  /// by the stable identifier (itemType where present, else the label).
  /// Null when the bike's schedule cannot be loaded (unresolved bike):
  /// items are then simply not offered, and the record saves with none.
  Map<String, String>? _scheduleItems(
    String? vehicleId,
    WidgetRef ref,
  ) {
    if (vehicleId == null) return null;
    final ruleAsync = ref.watch(serviceIntervalRuleProvider(vehicleId));
    return ruleAsync.whenOrNull(
      data: (rule) {
        final items = <String, String>{};
        for (final entry in rule.serviceSchedule) {
          for (final item in entry.maintenanceItems) {
            items[item.itemType ?? item.item] = item.item;
          }
        }
        return items;
      },
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _serviceDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) setState(() => _serviceDate = picked);
  }

  Future<void> _save() async {
    final serviceType = _serviceType.text.trim();
    if (serviceType.isEmpty) {
      setState(() => _error = 'Describe what was serviced.');
      return;
    }
    final odometer = int.tryParse(_odometer.text.trim());
    if (odometer == null || odometer < 0) {
      setState(() => _error = 'Enter a valid odometer reading (0 or above).');
      return;
    }
    final cost = _cost.text.trim().isEmpty
        ? null
        : double.tryParse(_cost.text.trim());
    if (_cost.text.trim().isNotEmpty && (cost == null || cost < 0)) {
      setState(() => _error = 'Enter a valid cost (0 or above).');
      return;
    }
    final serviceNumberText = _serviceNumber.text.trim();
    final serviceNumber =
        serviceNumberText.isEmpty ? null : int.tryParse(serviceNumberText);
    if (serviceNumberText.isNotEmpty &&
        (serviceNumber == null || serviceNumber <= 0)) {
      setState(() => _error = 'Service number must be 1 or above.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(serviceRecordRepositoryProvider)
          .create(
            record: ServiceRecord(
              id: const Uuid().v4(),
              serviceType: serviceType,
              odometerKm: odometer,
              serviceDate: _serviceDate,
              costInr: cost,
              serviceNumber: serviceNumber,
              maintenanceItems: _checkedItems.toList()..sort(),
              workshop: _workshop.text.trim().isEmpty
                  ? null
                  : _workshop.text.trim(),
              notes:
                  _notes.text.trim().isEmpty ? null : _notes.text.trim(),
              isScheduledRepair: _isScheduledRepair,
            ),
            bikeId: widget.bikeId,
            ownerUid: widget.uid,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Service saved — it will sync when back online.'),
        ),
      );
      if (!mounted) return;
      Navigator.maybePop(context);
    } on ServiceOdometerDecreasedException catch (e) {
      // Real validation failure: name the previous reading (T-305).
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            'Odometer below the previous service reading of '
            '${e.previousOdometerKm} km.';
      });
    } catch (_) {
      // Never expose raw exception text to the rider.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save the service. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bikeAsync = ref.watch(
      bikeStreamProvider((uid: widget.uid, bikeId: widget.bikeId)),
    );
    final vehicleId = bikeAsync.valueOrNull?.vehicleId;
    final scheduleItems = _scheduleItems(vehicleId, ref);

    return Scaffold(
      appBar: AppBar(title: const Text('Log service')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _serviceType,
              decoration: const InputDecoration(
                labelText: 'What was serviced',
                hintText: 'e.g. 3rd Free Service',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _odometer,
              decoration: const InputDecoration(
                labelText: 'Odometer (km)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Date: ${_serviceDate.year}-'
                    '${_serviceDate.month.toString().padLeft(2, '0')}-'
                    '${_serviceDate.day.toString().padLeft(2, '0')}',
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : _pickDate,
                  child: const Text('Change'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cost,
              decoration: const InputDecoration(
                labelText: 'Cost (₹, optional)',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _serviceNumber,
              decoration: const InputDecoration(
                labelText: 'Service number (optional)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<bool?>(
              initialValue: _isScheduledRepair,
              decoration: const InputDecoration(
                labelText: 'Scheduled or repair (optional)',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: true, child: Text('Scheduled')),
                DropdownMenuItem(value: false, child: Text('Repair')),
                DropdownMenuItem(value: null, child: Text('Unknown')),
              ],
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _isScheduledRepair = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _workshop,
              decoration: const InputDecoration(
                labelText: 'Workshop (optional)',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
              enabled: !_busy,
            ),
            if (scheduleItems != null && scheduleItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Items done',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final entry in scheduleItems.entries)
                CheckboxListTile(
                  value: _checkedItems.contains(entry.key),
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                          if (v == true) {
                            _checkedItems.add(entry.key);
                          } else {
                            _checkedItems.remove(entry.key);
                          }
                        }),
                  title: Text(entry.value),
                  subtitle: Text(entry.key),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
            ],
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
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save service'),
            ),
          ],
        ),
      ),
    );
  }
}
