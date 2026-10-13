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

import '../../../../core/theme/app_theme.dart';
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
  ConsumerState<ServiceEntryScreen> createState() => _ServiceEntryScreenState();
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

  // Screen-local MainStnd tokens (same design system as Add Bike and New
  // Fill-up): the maintenance feature keeps its own screen-local styling.
  static const _background = AppColors.loginBackground;
  static const _primaryText = Colors.white;
  static const _muted = Color(0xFFB4BDC7);
  static const _accent = AppColors.amber;
  static const _onAccent = AppColors.ink;
  static const _errorText = Color(0xFFFF8A80);
  static const _cardTop = Color(0xFF373E4D);
  static const _cardBottom = Color(0xFF2E3440);
  static const _fieldTop = Color(0xFF404A5E);
  static const _fieldBottom = Color(0xFF354052);
  static const _edge = Color(0xFF6B87AD);

  // Focus state drives the amber field icons. Listeners only repaint;
  // traversal order, keyboards, and validation are unchanged.
  final _serviceTypeFocus = FocusNode();
  final _odometerFocus = FocusNode();
  final _costFocus = FocusNode();
  final _serviceNumberFocus = FocusNode();
  final _workshopFocus = FocusNode();
  final _notesFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    for (final node in _allFocusNodes) {
      node.addListener(_onFocusChanged);
    }
  }

  List<FocusNode> get _allFocusNodes => [
    _serviceTypeFocus,
    _odometerFocus,
    _costFocus,
    _serviceNumberFocus,
    _workshopFocus,
    _notesFocus,
  ];

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final node in _allFocusNodes) {
      node.removeListener(_onFocusChanged);
      node.dispose();
    }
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
    final hasItems = scheduleItems != null && scheduleItems.isNotEmpty;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _primaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Log service',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ),
      // Scroll view is a safety net only: the compact rhythm below fits
      // one viewport with the keyboard closed on typical phones, matching
      // the Add Bike / Fill-up approach.
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _fieldLabel('What was serviced'),
                    _shell(
                      focused: _serviceTypeFocus.hasFocus,
                      child: TextField(
                        controller: _serviceType,
                        focusNode: _serviceTypeFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. 3rd Free Service',
                          icon: Icons.build_outlined,
                          focused: _serviceTypeFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Odometer (km)'),
                    _shell(
                      focused: _odometerFocus.hasFocus,
                      child: TextField(
                        controller: _odometer,
                        focusNode: _odometerFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. 5000',
                          icon: Icons.speed_outlined,
                          focused: _odometerFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Date: ${_serviceDate.year}-'
                            '${_serviceDate.month.toString().padLeft(2, '0')}-'
                            '${_serviceDate.day.toString().padLeft(2, '0')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _primaryText),
                          ),
                        ),
                        TextButton(
                          onPressed: _busy ? null : _pickDate,
                          style: TextButton.styleFrom(foregroundColor: _accent),
                          child: const Text('Change'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Cost (₹, optional)'),
                    _shell(
                      focused: _costFocus.hasFocus,
                      child: TextField(
                        controller: _cost,
                        focusNode: _costFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. 900',
                          icon: Icons.currency_rupee_outlined,
                          focused: _costFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Service number (optional)'),
                    _shell(
                      focused: _serviceNumberFocus.hasFocus,
                      child: TextField(
                        controller: _serviceNumber,
                        focusNode: _serviceNumberFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. 3',
                          icon: Icons.tag_outlined,
                          focused: _serviceNumberFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Scheduled or repair (optional)'),
                    _shell(
                      focused: false,
                      child: DropdownButtonFormField<bool?>(
                        initialValue: _isScheduledRepair,
                        decoration: _fieldDecoration(
                          hint: '',
                          icon: Icons.schedule_outlined,
                          focused: false,
                        ),
                        icon: const Icon(Icons.arrow_drop_down, color: _muted),
                        style: const TextStyle(color: _primaryText),
                        items: const [
                          DropdownMenuItem(
                            value: true,
                            child: Text('Scheduled'),
                          ),
                          DropdownMenuItem(value: false, child: Text('Repair')),
                          DropdownMenuItem(value: null, child: Text('Unknown')),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _isScheduledRepair = v),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Workshop (optional)'),
                    _shell(
                      focused: _workshopFocus.hasFocus,
                      child: TextField(
                        controller: _workshop,
                        focusNode: _workshopFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. KTM Service Center',
                          icon: Icons.store_outlined,
                          focused: _workshopFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        enabled: !_busy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fieldLabel('Notes (optional)'),
                    _shell(
                      focused: _notesFocus.hasFocus,
                      child: TextField(
                        controller: _notes,
                        focusNode: _notesFocus,
                        decoration: _fieldDecoration(
                          hint: 'e.g. Chain cleaned and lubed',
                          icon: Icons.notes_outlined,
                          focused: _notesFocus.hasFocus,
                        ),
                        style: const TextStyle(color: _primaryText),
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: 2,
                        textInputAction: TextInputAction.done,
                        enabled: !_busy,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasItems) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: _cardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Items done',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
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
                          title: Text(
                            entry.value,
                            style: const TextStyle(color: _primaryText),
                          ),
                          subtitle: Text(
                            entry.key,
                            style: const TextStyle(color: _muted),
                          ),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: _accent,
                          checkColor: _onAccent,
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: _errorText),
                    textAlign: TextAlign.center,
                  ),
                ),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _busy ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: _onAccent,
                    disabledBackgroundColor: _accent.withValues(alpha: 0.5),
                    disabledForegroundColor: _onAccent.withValues(alpha: 0.6),
                    elevation: 3,
                    shadowColor: _accent.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: _busy
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _onAccent,
                          ),
                        )
                      : const Text('Save service'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Small label above each field, matching Add Bike / Fill-up.
  static const _labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: _primaryText,
  );

  /// Label + tight top gap, shared by every field block.
  Widget _fieldLabel(String text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: _labelStyle),
        const SizedBox(height: 4),
      ],
    );
  }

  /// Deep navy gradient card, same values as Add Bike / Fill-up.
  static BoxDecoration _cardDecoration() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_cardTop, _cardBottom],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _edge.withValues(alpha: 0.5)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.25),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    );
  }

  /// Gradient shell behind one input: lighter blue-navy than the parent
  /// card, amber edge when [focused].
  static Widget _shell({required bool focused, required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_fieldTop, _fieldBottom],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: focused ? _accent : _edge.withValues(alpha: 0.55),
          width: focused ? 1.5 : 1.0,
        ),
      ),
      child: child,
    );
  }

  /// Login-style field decoration: hint + leading icon (amber when
  /// focused). Dense + compact icon slot keep the form within one
  /// viewport on typical phones.
  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    required bool focused,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _muted),
      filled: true,
      fillColor: Colors.transparent,
      isDense: true,
      prefixIcon: Icon(icon, color: focused ? _accent : _muted),
      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
    );
  }
}
