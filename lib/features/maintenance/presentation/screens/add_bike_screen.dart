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

/// Which catalog suggestion list is open below its field. At most one is
/// open at a time; tapping a suggestion commits canonical text and closes.
enum _SuggestField { none, brand, model, variant, year }

class _AddBikeScreenState extends ConsumerState<AddBikeScreen> {
  // Stage 1 controllers
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _variant = TextEditingController();
  final _year = TextEditingController();
  final _displacement = TextEditingController();
  bool _dontKnowDisplacement = false;

  _SuggestField _openField = _SuggestField.none;

  /// Cached catalog options, loaded on parent selection -- never per
  /// keystroke. Filtering below is in-memory over these lists.
  List<String> _brandOptions = const [];
  List<String> _modelOptions = const [];
  List<String> _variantOptions = const [];
  List<int> _yearOptions = const [];

  /// Canonical selections backing the dependents. A typed value counts as
  /// selected only when it exactly matches a cached canonical option
  /// (case-insensitive); anything else clears the dependents below it.
  String? _canonicalBrand;
  String? _canonicalModel;
  String? _canonicalVariant;

  /// True while the displacement field shows a catalog auto-fill rather
  /// than a user-typed value. Only an auto-filled value is ever cleared
  /// automatically; user input is left alone.
  bool _displacementAuto = false;

  /// Guards the async variant-to-displacement lookup against rapid
  /// re-selection: only the latest request may write.
  int _variantSeq = 0;

  // Stage 2 controllers
  final _registration = TextEditingController();
  final _purchaseDateCtrl = TextEditingController();
  final _odometer = TextEditingController();

  // Focus state drives the Login-style amber field icons. The listeners
  // only repaint; traversal order, keyboard types, and validation stay
  // exactly as before.
  final _brandFocus = FocusNode();
  final _modelFocus = FocusNode();
  final _variantFocus = FocusNode();
  final _yearFocus = FocusNode();
  final _displacementFocus = FocusNode();
  final _registrationFocus = FocusNode();
  final _purchaseFocus = FocusNode();
  final _odometerFocus = FocusNode();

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

  // MainStnd form visuals (same design system as the New Fill-up screen:
  // deep navy gradients, blue-grey edges, amber focus).
  static const _background = AppColors.loginBackground;

  /// Flat fill reused by the suggestion dropdown (shared token, not a
  /// copy). Text fields use the gradient shells below instead.
  static const _fieldFill = AppColors.fieldFill;

  /// Card gradient: deep navy/charcoal-blue.
  static const _cardTop = Color(0xFF373E4D);
  static const _cardBottom = Color(0xFF2E3440);

  /// Field gradient: slightly lighter blue-navy than the parent card.
  static const _fieldTop = Color(0xFF404A5E);
  static const _fieldBottom = Color(0xFF354052);

  /// Fine blue-grey edge used on cards and input surfaces.
  static const _edge = Color(0xFF6B87AD);
  static const _primaryText = Colors.white;
  static const _muted = Color(0xFFB4BDC7);
  static const _accent = AppColors.amber;
  static const _onAccent = AppColors.ink;
  static const _errorText = Color(0xFFFF8A80);

  @override
  void initState() {
    super.initState();
    // The Year field intentionally starts blank: no current-year default is
    // ever prefilled. An empty year parses to -1 at resolve time, which the
    // unchanged T-104 checks reject as a data integrity failure -- the same
    // path as any other unparseable year, with no silent substitution.
    _brandFocus.addListener(() => _onFocusChanged(_SuggestField.brand));
    _modelFocus.addListener(() => _onFocusChanged(_SuggestField.model));
    _variantFocus.addListener(() => _onFocusChanged(_SuggestField.variant));
    _yearFocus.addListener(() => _onFocusChanged(_SuggestField.year));
    // Repaint-only listeners for the Stage-2 shells (amber focus ring);
    // traversal and validation are unchanged.
    for (final node in [
      _registrationFocus,
      _purchaseFocus,
      _odometerFocus,
      _displacementFocus,
    ]) {
      node.addListener(_refresh);
    }
    _loadBrands();
  }

  /// Every field focus node, in form order.
  List<FocusNode> get _allFocusNodes => [
    _brandFocus,
    _modelFocus,
    _variantFocus,
    _yearFocus,
    _displacementFocus,
    _registrationFocus,
    _purchaseFocus,
    _odometerFocus,
  ];

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final node in _allFocusNodes) {
      node.dispose();
    }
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

  /// Focus gain opens that field's suggestion list; focus loss closes it.
  /// Committed controller text is never cleared here.
  void _onFocusChanged(_SuggestField field) {
    if (!mounted) return;
    final bool hasFocus;
    switch (field) {
      case _SuggestField.brand:
        hasFocus = _brandFocus.hasFocus;
        break;
      case _SuggestField.model:
        hasFocus = _modelFocus.hasFocus;
        break;
      case _SuggestField.variant:
        hasFocus = _variantFocus.hasFocus;
        break;
      case _SuggestField.year:
        hasFocus = _yearFocus.hasFocus;
        break;
      case _SuggestField.none:
        hasFocus = false;
        break;
    }
    setState(() {
      if (hasFocus) {
        _openField = field;
      } else if (_openField == field) {
        _openField = _SuggestField.none;
      }
    });
  }

  VehiclesRepository get _vehicles => ref.read(vehiclesRepositoryProvider);

  Future<void> _loadBrands() async {
    try {
      final List<String> brands = await _vehicles.distinctBrands();
      if (!mounted) return;
      setState(() => _brandOptions = brands);
    } catch (_) {
      // Discovery only: a failed read shows no suggestions, and resolution
      // still runs against whatever the catalog holds.
    }
  }

  Future<void> _loadModels(String brand) async {
    try {
      final List<String> models = await _vehicles.modelsForBrand(brand);
      if (!mounted || _canonicalBrand != brand) return;
      setState(() => _modelOptions = models);
    } catch (_) {
      // Same as brands: no suggestions, resolution unaffected.
    }
  }

  Future<void> _loadVariants(String brand, String model) async {
    try {
      final List<String> variants = await _vehicles.variantsForBrandModel(
        brand: brand,
        model: model,
      );
      if (!mounted || _canonicalBrand != brand || _canonicalModel != model) {
        return;
      }
      setState(() => _variantOptions = variants);
    } catch (_) {
      // Same as brands: no suggestions, resolution unaffected.
    }
  }

  /// The cached canonical option matching [text] exactly
  /// (case-insensitive), or null. Typing a full canonical name counts as
  /// selecting it; anything else counts as no selection.
  static String? _exactIn(List<String> options, String text) {
    final String query = text.trim().toLowerCase();
    if (query.isEmpty) return null;
    for (final String option in options) {
      if (option.toLowerCase() == query) return option;
    }
    return null;
  }

  static final RegExp _nonAlphanumericRun = RegExp(r'[^a-z0-9]+');

  /// Discovery-only normalization for suggestion filtering: lowercase
  /// alphanumeric content. Deliberately weaker than the T-104 resolver --
  /// suggestions may surface partial matches, but only the resolver
  /// decides eligibility.
  static String _normDiscovery(String value) =>
      value.trim().toLowerCase().replaceAll(_nonAlphanumericRun, '');

  /// In-memory filtering over already-loaded options: an empty query shows
  /// everything, otherwise the normalized query must appear inside the
  /// normalized option. No database read per keystroke.
  static List<String> _filterOptions(List<String> options, String query) {
    final String needle = _normDiscovery(query);
    if (needle.isEmpty) return options;
    return options
        .where((String o) => _normDiscovery(o).contains(needle))
        .toList();
  }

  /// Brand was typed or tapped: Model, Variant, Year, and Engine
  /// Displacement below it cannot survive a changed brand.
  void _onBrandChanged(String text) {
    final String? canonical = _exactIn(_brandOptions, text);
    setState(() {
      _canonicalBrand = canonical;
      _canonicalModel = null;
      _canonicalVariant = null;
      _model.text = '';
      _variant.text = '';
      _year.text = '';
      _clearAutoDisplacement();
      _modelOptions = const [];
      _variantOptions = const [];
      _yearOptions = const [];
    });
    if (canonical != null) _loadModels(canonical);
  }

  /// A brand suggestion was tapped: commit its canonical spelling, reload
  /// dependents, and close the list.
  void _selectBrand(String canonical) {
    _brand.text = canonical;
    _onBrandChanged(canonical);
    _brandFocus.unfocus();
  }

  /// Model was typed or tapped: Variant, Year, and Engine Displacement
  /// below it cannot survive a changed model.
  void _onModelChanged(String text) {
    final String? canonical = _canonicalBrand == null
        ? null
        : _exactIn(_modelOptions, text);
    setState(() {
      _canonicalModel = canonical;
      _canonicalVariant = null;
      _variant.text = '';
      _year.text = '';
      _clearAutoDisplacement();
      _variantOptions = const [];
      _yearOptions = const [];
    });
    final String? brand = _canonicalBrand;
    if (brand != null && canonical != null) _loadVariants(brand, canonical);
  }

  /// A model suggestion was tapped: commit its canonical spelling, reload
  /// dependents, and close the list.
  void _selectModel(String canonical) {
    _model.text = canonical;
    _onModelChanged(canonical);
    _modelFocus.unfocus();
  }

  /// Variant was typed or tapped: Engine Displacement is recalculated and
  /// the Year selection is cleared and regenerated from the catalog records
  /// for the new selection.
  void _onVariantChanged(String text) {
    setState(() {
      _canonicalVariant = _exactIn(_variantOptions, text);
      _year.text = '';
      _yearOptions = const [];
    });
    _loadYears();
    _recalcDisplacement();
  }

  /// A variant suggestion was tapped: commit its canonical spelling,
  /// recalculate displacement, regenerate years, and close the list.
  void _selectVariant(String canonical) {
    _variant.text = canonical;
    _onVariantChanged(canonical);
    _variantFocus.unfocus();
  }

  /// Loads the production years for the current brand/model/variant
  /// selection from the hydrated catalog. The triple-equality guard drops
  /// stale loads after rapid re-selection, like the model/variant loaders.
  /// The current year is read dynamically at call time, never hardcoded.
  Future<void> _loadYears() async {
    final String? brand = _canonicalBrand;
    final String? model = _canonicalModel;
    final String? variant = _canonicalVariant;
    if (brand == null || model == null || variant == null) return;
    try {
      final List<int> years = await _vehicles
          .productionYearsForBrandModelVariant(
            brand: brand,
            model: model,
            variant: variant,
            currentYear: DateTime.now().year,
          );
      if (!mounted ||
          _canonicalBrand != brand ||
          _canonicalModel != model ||
          _canonicalVariant != variant) {
        return;
      }
      setState(() => _yearOptions = years);
    } catch (_) {
      // Discovery-grade read: on failure the list simply stays empty and
      // the field shows guidance.
    }
  }

  /// A year suggestion was tapped: commit it and close the list. The year
  /// still flows through the normal Identify path, so T-104 production-year
  /// eligibility and ambiguity checks apply unchanged.
  void _selectYear(String year) {
    _year.text = year;
    _yearFocus.unfocus();
  }

  /// Must run inside setState: clears the displacement text and the
  /// auto-filled marker together, so they can never disagree.
  void _clearAutoDisplacement() {
    _displacement.clear();
    _displacementAuto = false;
  }

  /// Auto-fills displacement from the catalog when the current
  /// brand/model/variant selection identifies exactly one displacement.
  /// Zero or conflicting values fill nothing (the rider keeps manual input
  /// or `I don't know`); a stale auto-fill is cleared, user-typed text is
  /// left alone, and a checked `I don't know` is never overridden.
  Future<void> _recalcDisplacement() async {
    final int seq = ++_variantSeq;
    final String? brand = _canonicalBrand;
    final String? model = _canonicalModel;
    final String? variant = _canonicalVariant;
    if (_dontKnowDisplacement ||
        brand == null ||
        model == null ||
        variant == null) {
      if (_displacementAuto && mounted) {
        setState(_clearAutoDisplacement);
      }
      return;
    }
    late final List<double> displacements;
    try {
      displacements = await _vehicles.displacementsForBrandModelVariant(
        brand: brand,
        model: model,
        variant: variant,
      );
    } catch (_) {
      // Discovery-grade read: on failure the field simply stays as it is.
      return;
    }
    if (!mounted || seq != _variantSeq) return;
    setState(() {
      if (displacements.length == 1) {
        _displacement.text = _formatCc(displacements.single);
        _displacementAuto = true;
      } else if (_displacementAuto) {
        _clearAutoDisplacement();
      }
    });
  }

  /// Shortest exact round-trip display for a catalog displacement:
  /// whole values without `.0`, fractional values as stored.
  static String _formatCc(double cc) =>
      cc == cc.truncateToDouble() ? cc.toInt().toString() : cc.toString();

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
          _error = 'Bike was added, but we couldn\'t save the purchase date.';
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
        // The form scrolls under the bar when the keyboard opens: keep the
        // bar visually flat instead of picking up an M3 scroll tint.
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Add Bike',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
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

  /// Fill-up-style field: hint + leading icon (amber when focused) inside
  /// a gradient shell (see [_fieldShell]). Labels render above the field
  /// via [_labelStyle]. Dense + slightly reduced vertical padding keep the
  /// five-field stage inside one viewport on small phones.
  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    required bool focused,
    Widget? suffix,
    double vPad = 10.0,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _muted),
      filled: true,
      fillColor: Colors.transparent,
      isDense: true,
      prefixIcon: Icon(icon, color: focused ? _accent : _muted),
      // Compact icon slot keeps the five-field stage inside one viewport
      // on small phones; the 24px icon itself is unchanged.
      prefixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      suffixIcon: suffix,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: vPad),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
    );
  }

  /// Gradient shell behind one input: lighter blue-navy than the parent
  /// card, amber edge when [focused].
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

  /// Small label above each field, matching the Login screen.
  static const _labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: _primaryText,
  );

  /// Deep navy gradient card grouping a stage's fields.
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

  /// Fill-up-style primary CTA: MainStnd yellow, dark text, 14px corners,
  /// subtle elevation with a restrained amber glow.
  /// Loading/disabled/validation behavior is unchanged.
  Widget _primaryButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 44,
      child: ElevatedButton(
        onPressed: onPressed,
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
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
            : Text(label),
      ),
    );
  }

  Widget _errorBanner() {
    final error = _error;
    if (error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        error,
        style: const TextStyle(color: _errorText),
        textAlign: TextAlign.center,
      ),
    );
  }

  static const _headingStyle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: _primaryText,
    letterSpacing: -0.5,
  );

  /// One catalog suggestion list, shown directly below its field and
  /// aligned to the field's width by construction (same column). Each
  /// option shows only its canonical name -- never displacement, CC, or
  /// other metadata. [guidance] replaces the list when the parent
  /// selection is missing (a brand/model must be chosen first); otherwise
  /// an empty [options] shows a no-results state.
  Widget _suggestBox({
    required String field,
    required List<String> options,
    required String? guidance,
    required void Function(String) onSelected,
  }) {
    final String? message =
        guidance ??
        (options.isEmpty ? 'No matches — check the spelling.' : null);
    final List<Widget> rows;
    if (message != null) {
      rows = <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(message, style: const TextStyle(color: _muted)),
        ),
      ];
    } else {
      rows = <Widget>[
        for (final String option in options)
          InkWell(
            key: ValueKey('suggest-$field-$option'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelected(option),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text(option, style: const TextStyle(color: _primaryText)),
            ),
          ),
      ];
    }
    return Container(
      margin: const EdgeInsets.only(top: 6),
      constraints: const BoxConstraints(maxHeight: 208),
      decoration: BoxDecoration(
        color: _fieldFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.graphite),
      ),
      child: SingleChildScrollView(
        key: ValueKey('suggest-scroll-$field'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: rows,
        ),
      ),
    );
  }

  Widget _buildStage1() {
    final bool brandOpen = _openField == _SuggestField.brand;
    final bool modelOpen = _openField == _SuggestField.model;
    final bool variantOpen = _openField == _SuggestField.variant;
    final bool yearOpen = _openField == _SuggestField.year;
    final List<String> yearStrings = _yearOptions
        .map((int y) => y.toString())
        .toList();
    final List<String> filteredYears = _filterOptions(yearStrings, _year.text);
    final String? yearGuidance =
        _canonicalBrand == null ||
            _canonicalModel == null ||
            _canonicalVariant == null
        ? 'Select a brand, model, and variant first.'
        : (filteredYears.isEmpty
              ? 'No production years available for this selection.'
              : null);
    return GestureDetector(
      // Tapping empty space dismisses an open list (and the keyboard)
      // without clearing committed field text.
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Identify your bike',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _headingStyle,
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Brand', style: _labelStyle),
                const SizedBox(height: 3),
                Container(
                  decoration: _fieldShell(focused: _brandFocus.hasFocus),
                  child: TextField(
                    controller: _brand,
                    focusNode: _brandFocus,
                    onChanged: (_) => _onBrandChanged(_brand.text),
                    decoration: _fieldDecoration(
                      hint: 'e.g. KTM',
                      icon: Icons.store_outlined,
                      focused: _brandFocus.hasFocus,
                      vPad: 6.0,
                    ),
                    style: const TextStyle(color: _primaryText),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _modelFocus.requestFocus(),
                  ),
                ),
                if (brandOpen)
                  _suggestBox(
                    field: 'brand',
                    options: _filterOptions(_brandOptions, _brand.text),
                    guidance: null,
                    onSelected: _selectBrand,
                  ),
                const SizedBox(height: 6),
                const Text('Model', style: _labelStyle),
                const SizedBox(height: 3),
                Container(
                  decoration: _fieldShell(focused: _modelFocus.hasFocus),
                  child: TextField(
                    controller: _model,
                    focusNode: _modelFocus,
                    onChanged: (_) => _onModelChanged(_model.text),
                    decoration: _fieldDecoration(
                      hint: 'e.g. 390 Duke',
                      icon: Icons.two_wheeler,
                      focused: _modelFocus.hasFocus,
                      vPad: 6.0,
                    ),
                    style: const TextStyle(color: _primaryText),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _variantFocus.requestFocus(),
                  ),
                ),
                if (modelOpen)
                  _suggestBox(
                    field: 'model',
                    options: _filterOptions(_modelOptions, _model.text),
                    guidance: _canonicalBrand == null
                        ? 'Select a brand first.'
                        : null,
                    onSelected: _selectModel,
                  ),
                const SizedBox(height: 6),
                const Text('Variant', style: _labelStyle),
                const SizedBox(height: 3),
                Container(
                  decoration: _fieldShell(focused: _variantFocus.hasFocus),
                  child: TextField(
                    controller: _variant,
                    focusNode: _variantFocus,
                    onChanged: (_) => _onVariantChanged(_variant.text),
                    decoration: _fieldDecoration(
                      hint: 'e.g. Standard (leave blank for Standard)',
                      icon: Icons.tune_outlined,
                      focused: _variantFocus.hasFocus,
                      vPad: 6.0,
                    ),
                    style: const TextStyle(color: _primaryText),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _yearFocus.requestFocus(),
                  ),
                ),
                if (variantOpen)
                  _suggestBox(
                    field: 'variant',
                    options: _filterOptions(_variantOptions, _variant.text),
                    guidance: _canonicalBrand == null || _canonicalModel == null
                        ? 'Select a brand and model first.'
                        : null,
                    onSelected: _selectVariant,
                  ),
                const SizedBox(height: 6),
                const Text('Year', style: _labelStyle),
                const SizedBox(height: 3),
                Container(
                  decoration: _fieldShell(focused: _yearFocus.hasFocus),
                  child: TextField(
                    controller: _year,
                    focusNode: _yearFocus,
                    readOnly: true,
                    decoration: _fieldDecoration(
                      hint: 'e.g. 2024',
                      icon: Icons.calendar_today_outlined,
                      focused: _yearFocus.hasFocus,
                      vPad: 6.0,
                    ),
                    style: const TextStyle(color: _primaryText),
                  ),
                ),
                if (yearOpen)
                  _suggestBox(
                    field: 'year',
                    options: filteredYears,
                    guidance: yearGuidance,
                    onSelected: _selectYear,
                  ),
                const SizedBox(height: 6),
                const Text('Engine displacement (cc)', style: _labelStyle),
                const SizedBox(height: 3),
                Container(
                  decoration: _fieldShell(focused: _displacementFocus.hasFocus),
                  child: TextField(
                    controller: _displacement,
                    focusNode: _displacementFocus,
                    enabled: !_dontKnowDisplacement,
                    onChanged: (_) {
                      // Manual edits convert an auto-fill into a user value.
                      if (_displacementAuto) {
                        setState(() => _displacementAuto = false);
                      }
                    },
                    decoration: _fieldDecoration(
                      hint: 'e.g. 398.63',
                      icon: Icons.speed_outlined,
                      focused: _displacementFocus.hasFocus,
                      vPad: 6.0,
                    ),
                    style: const TextStyle(color: _primaryText),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _busy ? null : _resolve(),
                  ),
                ),
                if (_displacementAuto)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Auto-filled from the catalog.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 6),
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _dontKnowDisplacement,
                        activeColor: _accent,
                        checkColor: _onAccent,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: (v) => setState(() {
                          _dontKnowDisplacement = v ?? false;
                          if (_dontKnowDisplacement) _clearAutoDisplacement();
                        }),
                      ),
                      const Text(
                        'I don\'t know',
                        style: TextStyle(color: _primaryText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _errorBanner(),
          _primaryButton(
            label: 'Identify Bike',
            onPressed: _busy ? null : _resolve,
          ),
        ],
      ),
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
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(),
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
                    const SizedBox(height: 3),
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
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Registration number', style: _labelStyle),
              const SizedBox(height: 6),
              Container(
                decoration: _fieldShell(focused: _registrationFocus.hasFocus),
                child: TextField(
                  controller: _registration,
                  focusNode: _registrationFocus,
                  decoration: _fieldDecoration(
                    hint: 'e.g. KA02LN1123',
                    icon: Icons.badge_outlined,
                    focused: _registrationFocus.hasFocus,
                  ),
                  style: const TextStyle(color: _primaryText),
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _odometerFocus.requestFocus(),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Purchase date', style: _labelStyle),
              const SizedBox(height: 6),
              Container(
                decoration: _fieldShell(focused: _purchaseFocus.hasFocus),
                child: TextField(
                  controller: _purchaseDateCtrl,
                  focusNode: _purchaseFocus,
                  readOnly: true,
                  showCursor: false,
                  onTap: _busy ? null : _pickPurchaseDate,
                  decoration: _fieldDecoration(
                    hint: 'e.g. 2026-08-01',
                    icon: Icons.event_outlined,
                    focused: _purchaseFocus.hasFocus,
                    suffix: const Icon(Icons.calendar_today_outlined),
                  ),
                  style: const TextStyle(color: _primaryText),
                ),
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
              const Text('Current odometer (km)', style: _labelStyle),
              const SizedBox(height: 6),
              Container(
                decoration: _fieldShell(focused: _odometerFocus.hasFocus),
                child: TextField(
                  controller: _odometer,
                  focusNode: _odometerFocus,
                  decoration: _fieldDecoration(
                    hint: 'e.g. 5000',
                    icon: Icons.straighten_outlined,
                    focused: _odometerFocus.hasFocus,
                  ),
                  style: const TextStyle(color: _primaryText),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => (_busy || _saved) ? null : _createBike(),
                ),
              ),
            ],
          ),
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
