// T-315 — reminder settings screen (Android).
//
// Toggles per category + numeric lead-day editors with validation
// feedback. Saving persists to Drift, then reconciles immediately so
// the schedule reflects the new settings without waiting for the next
// trigger. Deliberately small: four identical category blocks.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/reminder_settings_repository.dart';
import '../providers/reminder_providers.dart';

class ReminderSettingsScreen extends ConsumerStatefulWidget {
  const ReminderSettingsScreen({super.key, required this.uid, this.onSaved});

  final String uid;

  /// Called after settings persist, so the caller (composition root)
  /// can reconcile immediately. Optional for tests.
  final Future<void> Function()? onSaved;

  @override
  ConsumerState<ReminderSettingsScreen> createState() =>
      _ReminderSettingsScreenState();
}

class _CategoryState {
  _CategoryState({
    required this.enabled,
    required this.controller,
  });

  bool enabled;
  final TextEditingController controller;
}

class _ReminderSettingsScreenState
    extends ConsumerState<ReminderSettingsScreen> {
  final _service = _CategoryState(
    enabled: true,
    controller: TextEditingController(),
  );
  final _insurance = _CategoryState(
    enabled: true,
    controller: TextEditingController(),
  );
  final _puc = _CategoryState(
    enabled: true,
    controller: TextEditingController(),
  );
  final _coverage = _CategoryState(
    enabled: true,
    controller: TextEditingController(),
  );

  bool _loaded = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _service.controller.dispose();
    _insurance.controller.dispose();
    _puc.controller.dispose();
    _coverage.controller.dispose();
    super.dispose();
  }

  int? _parse(TextEditingController controller) {
    final value = int.tryParse(controller.text.trim());
    if (value == null || value < 0 || value > 365) return null;
    return value;
  }

  Future<void> _save() async {
    final serviceLead = _parse(_service.controller);
    final insuranceLead = _parse(_insurance.controller);
    final pucLead = _parse(_puc.controller);
    final coverageLead = _parse(_coverage.controller);
    if (serviceLead == null ||
        insuranceLead == null ||
        pucLead == null ||
        coverageLead == null) {
      setState(
        () => _error =
            'Lead times must be whole days between 0 and 365.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final value = ReminderSettingsValue(
        serviceEnabled: _service.enabled,
        serviceLeadDays: serviceLead,
        insuranceEnabled: _insurance.enabled,
        insuranceLeadDays: insuranceLead,
        pucEnabled: _puc.enabled,
        pucLeadDays: pucLead,
        coverageEnabled: _coverage.enabled,
        coverageLeadDays: coverageLead,
      );
      await ref
          .read(reminderSettingsRepositoryProvider)
          .save(widget.uid, value);
      ref.invalidate(reminderSettingsProvider(widget.uid));
      // Settings changed: reconcile immediately (caller-supplied
      // T-315 trigger).
      await widget.onSaved?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reminder settings saved.')),
      );
      if (!mounted) return;
      Navigator.maybePop(context);
    } on ArgumentError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save settings. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(reminderSettingsProvider(widget.uid));
    final permissionAsync = ref.watch(reminderPermissionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reminder settings')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            permissionAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
              data: (permission) {
                if (permission.canSchedule) {
                  return const SizedBox.shrink();
                }
                final message = !permission.notificationsGranted
                    ? 'Notifications are disabled for MainStnd. Enable them '
                          'in Android Settings → Apps → MainStnd → '
                          'Notifications, or reminders cannot fire.'
                    : 'Exact alarms are not allowed for MainStnd. Open '
                          'Android Settings → Apps → MainStnd → Alarms & '
                          'reminders to allow them, or reminders may fire '
                          'late.';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    message,
                    style: const TextStyle(color: Colors.red),
                  ),
                );
              },
            ),
            settingsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Could not load settings.\n$err',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
              data: (settings) {
                if (!_loaded) {
                  _loaded = true;
                  _service.enabled = settings.serviceEnabled;
                  _service.controller.text =
                      settings.serviceLeadDays.toString();
                  _insurance.enabled = settings.insuranceEnabled;
                  _insurance.controller.text =
                      settings.insuranceLeadDays.toString();
                  _puc.enabled = settings.pucEnabled;
                  _puc.controller.text = settings.pucLeadDays.toString();
                  _coverage.enabled = settings.coverageEnabled;
                  _coverage.controller.text =
                      settings.coverageLeadDays.toString();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _categoryBlock(
                      title: 'Service reminders',
                      state: _service,
                    ),
                    _categoryBlock(
                      title: 'Insurance expiry reminders',
                      state: _insurance,
                    ),
                    _categoryBlock(
                      title: 'PUC expiry reminders',
                      state: _puc,
                    ),
                    _categoryBlock(
                      title: 'Coverage reminders',
                      state: _coverage,
                    ),
                    const SizedBox(height: 16),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Save'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryBlock({
    required String title,
    required _CategoryState state,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Switch(
                value: state.enabled,
                onChanged: _saving
                    ? null
                    : (v) => setState(() => state.enabled = v),
              ),
            ],
          ),
          TextField(
            controller: state.controller,
            decoration: const InputDecoration(
              labelText: 'Lead time (days, 0–365)',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            enabled: !_saving,
          ),
        ],
      ),
    );
  }
}
