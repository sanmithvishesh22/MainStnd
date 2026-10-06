// Add Bike -- two-stage flow backed by the existing T-104 resolver.
//
// Stage 1: vehicle identification (brand, model, variant, year, displacement).
// Stage 2: registration + purchase date + odometer (shown only after T-104
// resolves). The purchase date reuses the T-314 purchaseDate support: the
// same picker bounds, the same YYYY-MM-DD display, and persistence through
// BikeRepository.updatePurchaseDate after creation (D18 keeps create() to
// its 4-field shape, so the date is a field-only update like in T-314).
//
// The maintenance feature never imports auth. The uid and the
// defaultBikeId-update callback arrive from main.dart (composition root),
// following the T-111 / T-110 pattern.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/vehicles_repository.dart';
import '../../domain/vehicle_resolver.dart';
import '../providers/maintenance_providers.dart';

class AddBikeScreen extends ConsumerStatefulWidget {
  const AddBikeScreen({
    super.key,
    required this.uid,
    this.onBikeAdded,
    required this.updateDefaultBikeId,
  });

  final String uid;

  /// Called after a bike is successfully added so the caller can react
  /// (refresh, analytics). Data-only: navigation is owned by this screen,
  /// which pops itself with its own live context — a caller context may
  /// already be unmounted by the stream emission the save caused.
  /// Receives the new bikeId.
  final void Function(String bikeId)? onBikeAdded;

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
  final _purchaseDateCtrl = TextEditingController();
  final _odometer = TextEditingController();

  /// Selected purchase date, null when not set. Only ever assigned from the
  /// shared T-314 date picker below, whose first/last bounds enforce the
  /// established range (2000-01-01 through tomorrow); null means "not set",
  /// matching T-314's "I don't know" and the D18 absent-field shape.
  DateTime? _purchaseDate;

  // State
  bool _busy = false;
  String? _error;
  String? _resolvedVehicleId;
  bool _stage2 = false;

  /// Latched on successful creation: blocks a second Save submission while
  /// navigation completes, so a slow pop can never duplicate the bike.
  bool _saved = false;

  /// Confirmation state between a successful resolution and Stage 2.
  /// Holds the answered query (for the selected year) and the catalog row
  /// future. Null means "not confirming": Stage 1 shows instead.
  VehicleQuery? _confirmQuery;

  // MainStnd form visuals (same language as the auth screens).
  static const _background = AppColors.loginBackground;

  /// Same fill as the Login inputs (shared token, not a copy).
  static const _fieldFill = AppColors.fieldFill;
  static const _primaryText = Colors.white;
  static const _muted = Color(0xFFB4BDC7);
  static const _accent = AppColors.amber;
  static const _onAccent = AppColors.ink;
  static const _errorText = Color(0xFFFF8A80);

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
    _purchaseDateCtrl.dispose();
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
      final query = VehicleQuery(
        brand: _brand.text,
        model: _model.text,
        variant: _variant.text,
        selectedYear: int.tryParse(_year.text.trim()) ?? -1,
        selectedDisplacement: _parsedDisplacement(),
      );
      final outcome = await ref
          .read(vehicleResolutionServiceProvider)
          .resolveAndCapture(query);
      if (!mounted) return;

      if (outcome.resolution.isResolved) {
        // Resolved: show the confirmation state instead of jumping
        // silently to Stage 2. The catalog row is read for display only;
        // creation still uses only the resolved vehicleId.
        final vehicleId = outcome.resolution.vehicleId!;
        setState(() {
          _resolvedVehicleId = vehicleId;
          _confirmQuery = query;
        });
      } else if (outcome.resolution.isUnresolved) {
        setState(() {
          _error =
              'We couldn\'t identify your bike.\n'
              'Please check the bike details and try again.';
        });
      } else {
        // dataIntegrityFailure
        setState(() {
          _error =
              'We couldn\'t safely identify your bike.\n'
              'Please try again later.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error =
            'We couldn\'t safely identify your bike.\n'
            'Please try again later.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// YYYY-MM-DD, the same display the T-314 purchase-date row uses.
  static String _dateLabel(DateTime date) =>
      '${date.year}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Shared T-314 picker bounds: 2000-01-01 through tomorrow. The bounds
  /// themselves are the validation -- a date can only be set inside them,
  /// so no new range rule is invented here.
  Future<void> _pickPurchaseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate ?? now,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _purchaseDate = picked;
      _purchaseDateCtrl.text = _dateLabel(picked);
    });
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
      bikeId = await ref
          .read(bikeRepositoryProvider)
          .create(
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
        _error =
            'Bike was added, but we couldn\'t set it as your '
            'default bike.';
      });
      // Do NOT delete the bike. The partial state is intentional.
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      widget.onBikeAdded?.call(bikeId);
      return;
    }

    // Persist the purchase date through the existing T-314 support when
    // one was selected. Null (not set) keeps the D18 absent-field shape.
    // A date failure must not lose the bike: same partial-state handling
    // as the default-bike failure above.
    final purchaseDate = _purchaseDate;
    if (purchaseDate != null) {
      try {
        await ref
            .read(bikeRepositoryProvider)
            .updatePurchaseDate(
              uid: widget.uid,
              bikeId: bikeId,
              purchaseDate: purchaseDate,
            );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error =
              'Bike was added, but we couldn\'t save the purchase date.';
        });
        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
        widget.onBikeAdded?.call(bikeId);
        return;
      }
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _saved = true;
    });

    // Both succeeded.
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Bike added')));
    // Navigation is owned here, with this route's own live context: a
    // caller context may already be unmounted — the bikes stream emission
    // caused by the create above unmounts whatever showed the empty state.
    // Same destination as before: everything above the home route goes.
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onBikeAdded?.call(bikeId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _primaryText,
        elevation: 0,
        title: const Text('Add Bike'),
      ),
      // Header stays on top; the form group is vertically centered below
      // it via Expanded + Center. The scroll view only scrolls when the
      // content genuinely overflows (small screens / open keyboard).
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    child: _stage2
                        ? _buildStage2()
                        : _confirmQuery != null
                        ? _buildConfirm()
                        : _buildStage1(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({required String label, String? hint}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _primaryText),
      hintText: hint,
      hintStyle: const TextStyle(color: _muted),
      filled: true,
      fillColor: _fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.graphite),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _accent, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.graphite),
      ),
    );
  }

  Widget _primaryButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 50,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: _onAccent,
          disabledBackgroundColor: _accent.withValues(alpha: 0.5),
          elevation: 3,
          shadowColor: Colors.black.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        child: _busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _onAccent,
                ),
              )
            : Text(label),
      ),
    );
  }

  Widget _errorBanner() {
    final error = _error;
    if (error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        error,
        style: const TextStyle(color: _errorText),
        textAlign: TextAlign.center,
      ),
    );
  }

  static const _headingStyle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: _primaryText,
    letterSpacing: -0.5,
  );

  Widget _buildStage1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Identify your bike',
          textAlign: TextAlign.center,
          style: _headingStyle,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _brand,
          decoration: _fieldDecoration(label: 'Brand', hint: 'e.g. KTM'),
          style: const TextStyle(color: _primaryText),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _model,
          decoration: _fieldDecoration(label: 'Model', hint: 'e.g. 390 Duke'),
          style: const TextStyle(color: _primaryText),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _variant,
          decoration: _fieldDecoration(
            label: 'Variant',
            hint: 'e.g. Standard (leave blank for Standard)',
          ),
          style: const TextStyle(color: _primaryText),
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _year,
          decoration: _fieldDecoration(label: 'Year'),
          style: const TextStyle(color: _primaryText),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _displacement,
          enabled: !_dontKnowDisplacement,
          decoration: _fieldDecoration(
            label: 'Engine displacement (cc)',
            hint: 'e.g. 398.63',
          ),
          style: const TextStyle(color: _primaryText),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 4),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: _dontKnowDisplacement,
                activeColor: _accent,
                checkColor: _onAccent,
                onChanged: (v) => setState(() {
                  _dontKnowDisplacement = v ?? false;
                  if (_dontKnowDisplacement) _displacement.clear();
                }),
              ),
              const Text(
                'I don\'t know',
                style: TextStyle(color: _primaryText),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _errorBanner(),
        _primaryButton(
          label: 'Identify Bike',
          onPressed: _busy ? null : _resolve,
        ),
      ],
    );
  }

  /// Confirmation between resolution and Stage 2. Shows only catalog
  /// data for the resolved vehicleId plus the rider-selected year — never
  /// invented. Confirm enters the existing Stage 2; Edit returns to the
  /// untouched Stage 1 inputs.
  Widget _buildConfirm() {
    final query = _confirmQuery!;
    final vehicleId = _resolvedVehicleId!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Bike Identified',
          textAlign: TextAlign.center,
          style: _headingStyle,
        ),
        const SizedBox(height: 6),
        const Text(
          'We found a matching vehicle.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 14),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF2C2F38),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: FutureBuilder<VehicleRow?>(
            future: ref.watch(vehiclesRepositoryProvider).findById(vehicleId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final row = snapshot.data;
              final name = row != null
                  ? VehiclesRepository.displayName(row)
                  : vehicleId;
              final details = <_DetailRow>[];
              if (row != null) {
                if (row.brand.trim().isNotEmpty) {
                  details.add(_DetailRow('Brand', row.brand));
                }
                if (row.model.trim().isNotEmpty) {
                  details.add(_DetailRow('Model', row.model));
                }
                final variant = (row.variant ?? '').trim();
                if (variant.isNotEmpty) {
                  details.add(_DetailRow('Variant', variant));
                }
                details.add(
                  _DetailRow(
                    'Engine displacement',
                    '${row.engineDisplacement} cc',
                  ),
                );
              }
              if (query.selectedYear > 0) {
                details.add(_DetailRow('Year', query.selectedYear.toString()));
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _accent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.two_wheeler,
                          color: _onAccent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 4),
                    for (final detail in details)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              detail.label,
                              style: const TextStyle(color: _muted),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                detail.value,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: _primaryText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        _primaryButton(
          label: 'Confirm Bike',
          onPressed: () => setState(() => _stage2 = true),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() {
            _confirmQuery = null;
            _resolvedVehicleId = null;
            _error = null;
          }),
          style: TextButton.styleFrom(foregroundColor: _accent),
          child: const Text('Edit Details'),
        ),
      ],
    );
  }

  Widget _buildStage2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Bike identified',
          textAlign: TextAlign.center,
          style: _headingStyle,
        ),
        const SizedBox(height: 6),
        const Text(
          'Enter the remaining details to add your bike.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 14),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _registration,
          decoration: _fieldDecoration(
            label: 'Registration number',
            hint: 'e.g. KA02LN1123',
          ),
          style: const TextStyle(color: _primaryText),
          textCapitalization: TextCapitalization.characters,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _purchaseDateCtrl,
          readOnly: true,
          showCursor: false,
          onTap: _busy ? null : _pickPurchaseDate,
          decoration: _fieldDecoration(
            label: 'Purchase date',
            hint: 'e.g. 2026-08-01',
          ),
          style: const TextStyle(color: _primaryText),
        ),
        if (_purchaseDate != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: _accent),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _purchaseDate = null;
                      _purchaseDateCtrl.clear();
                    }),
              child: const Text('Clear'),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _odometer,
          decoration: _fieldDecoration(
            label: 'Current odometer (km)',
            hint: 'e.g. 5000',
          ),
          style: const TextStyle(color: _primaryText),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 16),
        _errorBanner(),
        _primaryButton(
          label: 'Add Bike',
          onPressed: (_busy || _saved) ? null : _createBike,
        ),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: _accent),
          onPressed: _busy
              ? null
              : () => setState(() {
                  _stage2 = false;
                  _confirmQuery = null;
                  _resolvedVehicleId = null;
                  _error = null;
                }),
          child: const Text('Back to bike identification'),
        ),
      ],
    );
  }
}

/// One labeled vehicle fact for the confirmation card.
class _DetailRow {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;
}
