// T-315 — reminder settings screen (Android).
//
// Toggles per category + numeric lead-day editors with validation
// feedback. Saving persists to Drift, then reconciles immediately so
// the schedule reflects the new settings without waiting for the next
// trigger. Deliberately small: four identical category blocks.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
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
  _CategoryState({required this.enabled, required this.controller});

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

  // Screen-local MainStnd tokens (same design system as Add Bike and
  // New Fill-up): the reminders feature keeps its own screen-local
  // styling and never imports other features' UI.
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
  final _serviceFocus = FocusNode();
  final _insuranceFocus = FocusNode();
  final _pucFocus = FocusNode();
  final _coverageFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    for (final node in _allFocusNodes) {
      node.addListener(_onFocusChanged);
    }
  }

  List<FocusNode> get _allFocusNodes => [
    _serviceFocus,
    _insuranceFocus,
    _pucFocus,
    _coverageFocus,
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
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _primaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        // Compact bar (same as the history header): more room for the
        // single-screen form below.
        toolbarHeight: 48,
        title: const Text(
          'Reminder settings',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        // Single scroll view (never nested): with the keyboard closed the
        // compact content below fits one viewport so nothing scrolls; when
        // the keyboard opens and shrinks the body, the same view scrolls
        // and each focused TextField scrolls itself into view via its
        // default scrollPadding. This mirrors Add Bike / New Fill-up.
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(
            left: 16,
            right: 16,
            top: 6,
            bottom: 4,
          ),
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
                            'Notifications.'
                      : 'Exact alarms are not allowed for MainStnd. Open '
                            'Android Settings → Apps → MainStnd → Alarms & '
                            'reminders.';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _errorText.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _errorText.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_outlined,
                          color: _accent,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            message,
                            style: const TextStyle(
                              color: _errorText,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              settingsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Text(
                    'Could not load settings.\n$err',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _errorText),
                  ),
                ),
                data: (settings) {
                  if (!_loaded) {
                    _loaded = true;
                    _service.enabled = settings.serviceEnabled;
                    _service.controller.text = settings.serviceLeadDays
                        .toString();
                    _insurance.enabled = settings.insuranceEnabled;
                    _insurance.controller.text = settings.insuranceLeadDays
                        .toString();
                    _puc.enabled = settings.pucEnabled;
                    _puc.controller.text = settings.pucLeadDays.toString();
                    _coverage.enabled = settings.coverageEnabled;
                    _coverage.controller.text = settings.coverageLeadDays
                        .toString();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: _cardDecoration(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _categorySection(
                              title: 'Service reminders',
                              state: _service,
                              focusNode: _serviceFocus,
                              nextFocus: _insuranceFocus,
                            ),
                            const _SectionDivider(),
                            _categorySection(
                              title: 'Insurance expiry reminders',
                              state: _insurance,
                              focusNode: _insuranceFocus,
                              nextFocus: _pucFocus,
                            ),
                            const _SectionDivider(),
                            _categorySection(
                              title: 'PUC expiry reminders',
                              state: _puc,
                              focusNode: _pucFocus,
                              nextFocus: _coverageFocus,
                            ),
                            const _SectionDivider(),
                            _categorySection(
                              title: 'Coverage reminders',
                              state: _coverage,
                              focusNode: _coverageFocus,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: _errorText),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      SizedBox(
                        height: 42,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: _onAccent,
                            disabledBackgroundColor: _accent.withValues(
                              alpha: 0.5,
                            ),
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
                          child: _saving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _onAccent,
                                  ),
                                )
                              : const Text('Save'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Deep navy gradient card grouping the four reminder sections.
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

  /// Gradient shell behind one lead-time field: lighter blue-navy than the
  /// parent card, amber edge when [focused].
  static BoxDecoration _fieldShell({required bool focused}) {
    return BoxDecoration(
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
    );
  }

  static const _labelStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: _primaryText,
  );

  /// One reminder section: title + toggle row, then its lead-time field.
  /// Controllers, validation, keyboards, and enabled gating are unchanged.
  Widget _categorySection({
    required String title,
    required _CategoryState state,
    required FocusNode focusNode,
    FocusNode? nextFocus,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              // Single line at any width: scales down instead of wrapping
              // or truncating, so section heights stay predictable.
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _primaryText,
                  ),
                ),
              ),
            ),
            Switch(
              value: state.enabled,
              activeThumbColor: _accent,
              // Compact hit area so four sections fit one viewport; the
              // row itself remains the visual target.
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => state.enabled = v),
            ),
          ],
        ),
        const SizedBox(height: 5),
        const Text('Lead time (days, 0–365)', style: _labelStyle),
        const SizedBox(height: 4),
        Container(
          decoration: _fieldShell(focused: focusNode.hasFocus),
          child: TextField(
            controller: state.controller,
            focusNode: focusNode,
            decoration: InputDecoration(
              hintText: 'e.g. 30',
              hintStyle: const TextStyle(color: _muted),
              filled: true,
              fillColor: Colors.transparent,
              isDense: true,
              prefixIcon: Icon(
                Icons.schedule_outlined,
                color: focusNode.hasFocus ? _accent : _muted,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 28,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
            ),
            style: const TextStyle(color: _primaryText, fontSize: 13),
            keyboardType: TextInputType.number,
            textInputAction: nextFocus == null
                ? TextInputAction.done
                : TextInputAction.next,
            onSubmitted: (_) => nextFocus?.requestFocus(),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            enabled: !_saving,
          ),
        ),
      ],
    );
  }
}

/// Hairline separator between reminder sections.
class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        SizedBox(height: 5),
        Divider(height: 1, color: Colors.white12),
        SizedBox(height: 5),
      ],
    );
  }
}
