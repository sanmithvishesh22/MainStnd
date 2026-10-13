// T-206 / Phase 2 — minimal fill-up entry screen.
//
// The smallest production-appropriate UI that drives the already-shipped
// contracts end to end, without redesigning the fuel module or touching any
// data / sync / OCR contract:
//   * T-201  FillUpRepository.create() — persists locally, enqueues the sync
//            row, and fires the debounced outbound drain (D4 seam) on commit.
//   * T-202  MileageCalculator — average km/L across consecutive fill-ups,
//            over the local
//            read path (readAllByTimestamp).
//   * T-206  on-device OCR — pick a receipt photo, run fuelOcrServiceProvider,
//            and PRE-FILL the editable fields. An unreadable receipt degrades
//            silently to manual entry (D206-27/31): no error state. The
//            tank-full gauge hint is NEVER auto-applied (D206-15) — the rider
//            owns that toggle.
//   * T-110  a saved-but-unsynced fill-up leaves dirty rider data, so the home
//            screen's sign-out guard refuses sign-out until it syncs.
//
// Persistence only ever happens after an explicit confirmation dialog.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/fill_up.dart';
import '../../domain/ocr/ocr_suggestions.dart';
import '../providers/fuel_providers.dart';
import '../../../../core/bikes/bike_repository.dart';
import '../../../../core/theme/app_theme.dart';

/// Test seam for receipt capture. Production picks one image from the gallery
/// via image_picker: the Android photo picker needs no runtime permission
/// (unlike the camera, which would also need a manifest &lt;queries&gt; intent
/// this app does not declare) and lets the on-device acceptance run against
/// pre-saved test receipts. Returns the image path, or null if the rider
/// backed out. Widget tests override this to supply a fixed path without the
/// platform channel.
final receiptImagePickerProvider = Provider<Future<String?> Function()>((ref) {
  return () async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    return picked?.path;
  };
});

class FillUpEntryScreen extends ConsumerStatefulWidget {
  const FillUpEntryScreen({
    super.key,
    required this.uid,
    required this.bikeId,
    this.bikes,
    this.defaultBikeId,
  });

  final String uid;

  /// The target bike, resolved by the composition root (main.dart) from the
  /// rider's bikes + default bike. The fuel feature never reads Auth or
  /// Maintenance providers (Rules.md Section 8): cross-feature composition
  /// lives in main.dart, which already guarantees a non-empty bike list here.
  final String bikeId;

  /// The rider's bikes for the in-screen selector. Optional: null (or empty)
  /// keeps the historical behavior — the form always targets [bikeId] and no
  /// selector is shown. Supplied by callers that already hold the list.
  final List<Bike>? bikes;

  /// The persisted default, used only to label the default row and to fall
  /// back when [bikeId] is no longer in [bikes]. Never written by this
  /// screen: selection here is local to this fill-up.
  final String? defaultBikeId;

  @override
  ConsumerState<FillUpEntryScreen> createState() => _FillUpEntryScreenState();
}

class _FillUpEntryScreenState extends ConsumerState<FillUpEntryScreen> {
  final _odometerCtrl = TextEditingController();
  final _litresCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  bool _isFullTank = true;
  bool _odometerWasReset = false;
  DateTime? _ocrDate; // set only if OCR read a date; else save uses now().
  bool _busy = false;

  // Local MainStnd form tokens (same hue family as the Login screen):
  // the fuel feature keeps its own screen-local styling and never imports
  // auth UI.
  static const _background = AppColors.loginBackground;
  static const _primaryText = Colors.white;
  static const _muted = Color(0xFFB4BDC7);
  static const _accent = AppColors.amber;
  static const _onAccent = AppColors.ink;

  /// Card gradient: deep navy/charcoal-blue, lighter than coal so cards
  /// read as surfaces over the blue background.
  static const _cardTop = Color(0xFF373E4D);
  static const _cardBottom = Color(0xFF2E3440);

  /// Field gradient: slightly lighter blue-navy than the parent card.
  static const _fieldTop = Color(0xFF404A5E);
  static const _fieldBottom = Color(0xFF354052);

  /// Scan pill gradient: dark navy, darker than the cards.
  static const _scanTop = Color(0xFF33405A);
  static const _scanBottom = Color(0xFF232C42);

  /// Fine blue-grey edge used on cards and input surfaces.
  static const _edge = Color(0xFF6B87AD);

  // Focus state drives the amber field icons. Listeners only repaint;
  // traversal order, keyboards, and validation are unchanged.
  final _odometerFocus = FocusNode();
  final _litresFocus = FocusNode();
  final _costFocus = FocusNode();

  /// True after a scan populated one or more fields, until the next scan
  /// or save attempt. Drives the lightweight "filled from receipt" banner;
  /// never locks the fields, which stay fully editable.
  bool _ocrPopulated = false;

  /// Locally selected bike for THIS fill-up. Null means "no selector":
  /// every path falls back to [FillUpEntryScreen.bikeId]. Initialized once
  /// in [initState] and never silently changed afterwards.
  String? _selectedBikeId;

  @override
  void initState() {
    super.initState();
    for (final node in _allFocusNodes) {
      node.addListener(_onFocusChanged);
    }
    final bikes = widget.bikes;
    if (bikes == null || bikes.isEmpty) return;
    // A sold initial bike is treated as unavailable: fall back to the
    // existing active/default-bike resolution (which never returns sold,
    // and null when nothing is eligible) rather than targeting sold.
    final initialOk = bikes.any(
      (b) => b.bikeId == widget.bikeId && b.status != BikeStatus.sold,
    );
    if (initialOk) {
      _selectedBikeId = widget.bikeId;
    } else {
      _selectedBikeId = effectiveActiveBikeId(
        bikes: bikes,
        defaultBikeId: widget.defaultBikeId,
      );
    }
  }

  /// Eligible (non-sold) bikes for the selector. Empty when the selector
  /// is hidden or when nothing is eligible.
  List<Bike> get _eligibleBikes {
    final bikes = widget.bikes;
    if (bikes == null) return const [];
    return availableBikes(bikes);
  }

  /// The bike this fill-up will be saved against. Always explicit: the
  /// local selection when the selector is shown, else the composition
  /// root's resolved bike.
  String get _effectiveBikeId => _selectedBikeId ?? widget.bikeId;

  bool get _showSelector =>
      widget.bikes != null && widget.bikes!.isNotEmpty;

  /// Display name without any provider: registration first, else the
  /// catalog vehicle id. Matches the dashboard tile fallback language.
  String _bikeLabel(String bikeId) {
    final bikes = widget.bikes;
    if (bikes == null) return bikeId;
    for (final bike in bikes) {
      if (bike.bikeId == bikeId) {
        final reg = bike.registrationNumber;
        if (reg != null && reg.isNotEmpty) return reg;
        return bike.vehicleId;
      }
    }
    return bikeId;
  }

  /// Every field focus node, in form order.
  List<FocusNode> get _allFocusNodes => [
    _odometerFocus,
    _litresFocus,
    _costFocus,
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
    _odometerCtrl.dispose();
    _litresCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  int? get _odometer => int.tryParse(_odometerCtrl.text.trim());
  double? get _litres => double.tryParse(_litresCtrl.text.trim());
  num? get _cost {
    final t = _costCtrl.text.trim();
    return t.isEmpty ? null : double.tryParse(t);
  }

  bool get _canSave =>
      (_litres ?? 0) > 0 &&
      (_odometer ?? -1) >= 0 &&
      // No eligible bike (all sold): nothing valid to save against.
      (!_showSelector || _selectedBikeId != null);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _primaryText,
        elevation: 0,
        // The form scrolls under the bar: stay flat instead of picking up
        // an M3 scroll tint.
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'New fill-up',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: _buildForm(context, _effectiveBikeId),
    );
  }

  /// Login-style field: hint + leading icon (amber when focused) inside a
  /// gradient shell (see [_fieldShell]). Dense + compact icon slot keep
  /// the whole form reachable on small phones.
  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    required bool focused,
    double vPad = 10.0,
    double iconBox = 40.0,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _muted),
      filled: true,
      fillColor: Colors.transparent,
      isDense: true,
      prefixIcon: Icon(icon, color: focused ? _accent : _muted),
      prefixIconConstraints: BoxConstraints(
        minWidth: iconBox,
        minHeight: iconBox,
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: vPad),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
    );
  }

  /// Gradient shell behind one input (or the bike selector): lighter
  /// blue-navy than the parent card, amber edge when [focused].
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

  /// Deep navy gradient card grouping related rows. Fine blue-grey edge
  /// with a soft shadow for restrained depth.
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

  Widget _buildForm(BuildContext context, String bikeId) {
    // Bottom SafeArea keeps Save above the Android navigation bar. Top is
    // already handled by the AppBar, so only the bottom inset applies.
    // The ListView stays for keyboard-open scrolling and the existing
    // scroll-based tests, but the content is sized (with a compact rhythm
    // on shorter screens) to fit one viewport with the keyboard closed,
    // so it never needs to scroll there.
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, viewport) {
          final compact = viewport.maxHeight < 660;
          final pad = compact ? 10.0 : 12.0;
          final blockGap = compact ? 8.0 : 10.0;
          final cardPad = compact ? 10.0 : 12.0;
          const labelGap = 4.0;
          final fieldGap = compact ? 6.0 : 8.0;
          final fieldVPad = compact ? 8.0 : 10.0;
          final scanH = compact ? 44.0 : 48.0;
          final saveH = compact ? 44.0 : 48.0;
          return ListView(
            padding: EdgeInsets.all(pad),
            children: [
              if (_showSelector) ...[
                const Text('Bike', style: _labelStyle),
                const SizedBox(height: labelGap),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _busy ? null : _showBikeSelector,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: compact ? 6.0 : 8.0,
                    ),
                    decoration: _fieldShell(focused: false),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.two_wheeler,
                            color: _onAccent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _bikeLabel(_effectiveBikeId),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _primaryText,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: _muted),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: blockGap),
              ],
              if (_showSelector && _selectedBikeId == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text(
                    'No active bike available. Sold bikes cannot take fill-ups.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted),
                  ),
                ),
              if (_ocrPopulated)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome, size: 16, color: _accent),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Filled from receipt — please review.',
                          style: TextStyle(fontSize: 12, color: _muted),
                        ),
                      ),
                    ],
                  ),
                ),
              _ScanReceiptButton(
                height: scanH,
                onPressed: _busy ? null : _scan,
              ),
              const SizedBox(height: 6),
              const Text(
                'Optional: fill the fields from a receipt photo. You can edit '
                'anything before saving.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
              SizedBox(height: blockGap),
              Container(
                padding: EdgeInsets.all(cardPad),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Odometer (km)', style: _labelStyle),
                    const SizedBox(height: labelGap),
                    Container(
                      decoration: _fieldShell(focused: _odometerFocus.hasFocus),
                      child: TextField(
                        key: const Key('odometerField'),
                        controller: _odometerCtrl,
                        focusNode: _odometerFocus,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        style: const TextStyle(color: _primaryText),
                        decoration: _fieldDecoration(
                          hint: 'e.g. 5000',
                          icon: Icons.speed_outlined,
                          focused: _odometerFocus.hasFocus,
                          vPad: fieldVPad,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    SizedBox(height: fieldGap),
                    const Text('Litres', style: _labelStyle),
                    const SizedBox(height: labelGap),
                    Container(
                      decoration: _fieldShell(focused: _litresFocus.hasFocus),
                      child: TextField(
                        key: const Key('litresField'),
                        controller: _litresCtrl,
                        focusNode: _litresFocus,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        style: const TextStyle(color: _primaryText),
                        decoration: _fieldDecoration(
                          hint: 'e.g. 10.5',
                          icon: Icons.local_gas_station_outlined,
                          focused: _litresFocus.hasFocus,
                          vPad: fieldVPad,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    SizedBox(height: fieldGap),
                    const Text('Cost (₹, optional)', style: _labelStyle),
                    const SizedBox(height: labelGap),
                    Container(
                      decoration: _fieldShell(focused: _costFocus.hasFocus),
                      child: TextField(
                        key: const Key('costField'),
                        controller: _costCtrl,
                        focusNode: _costFocus,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.done,
                        style: const TextStyle(color: _primaryText),
                        decoration: _fieldDecoration(
                          hint: 'e.g. 900',
                          icon: Icons.currency_rupee_outlined,
                          focused: _costFocus.hasFocus,
                          vPad: fieldVPad,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: blockGap),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    // Own Material per tile: the card paints its background on a
                    // DecoratedBox, which would otherwise hide the tile ink
                    // (framework debug assert). Transparent here keeps the card
                    // visible underneath.
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        title: const Text(
                          'Full tank',
                          style: TextStyle(
                            color: _primaryText,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: const Text(
                          'Mileage is averaged across consecutive fill-ups',
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                        value: _isFullTank,
                        activeThumbColor: _accent,
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        onChanged: (v) => setState(() => _isFullTank = v),
                      ),
                    ),
                    const Divider(
                      height: 1,
                      indent: 4,
                      endIndent: 4,
                      color: Colors.white12,
                    ),
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        title: const Text(
                          'Odometer was reset',
                          style: TextStyle(
                            color: _primaryText,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: const Text(
                          'Allow a reading lower than the previous one',
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                        value: _odometerWasReset,
                        activeThumbColor: _accent,
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                        ),
                        onChanged: (v) => setState(() => _odometerWasReset = v),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: blockGap),
              SizedBox(
                height: saveH,
                child: ElevatedButton(
                  onPressed: (_canSave && !_busy)
                      ? () => _confirmAndSave(context, bikeId)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: _onAccent,
                    disabledBackgroundColor: _accent.withValues(alpha: 0.45),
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
                  child: const Text('Save fill-up'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Pick a receipt photo and run the existing on-device OCR service, then
  /// pre-fill the editable fields. Unreadable receipts leave the form as plain
  /// manual entry — no error state (D206-27/31).
  ///
  /// Scan never saves: recognized fields only pre-fill the editable form,
  /// the rider reviews/corrects, and persistence happens solely through
  /// the explicit Save confirmation. Cancellation is silent; picker and
  /// engine failures surface a generic message while the form stays intact.
  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _ocrPopulated = false;
    });
    try {
      final pick = ref.read(receiptImagePickerProvider);
      String? path;
      try {
        path = await pick();
      } catch (_) {
        // Picker/platform failure: form untouched, rider enters manually.
        if (mounted) {
          _snack('Could not open the image picker. Enter the fill-up manually.');
        }
        return;
      }
      // Cancellation is intentional: no message, no state change.
      if (path == null) return;

      final service = ref.read(fuelOcrServiceProvider);
      service.onEngineError = (_) {
        if (mounted) {
          _snack('Could not run text recognition. Enter the fill-up manually.');
        }
      };
      FuelOcrSuggestions suggestions;
      try {
        suggestions = await service.processPhoto(
          imagePath: path,
          type: FuelPhotoType.receipt,
        );
      } finally {
        service.onEngineError = null;
      }
      if (!mounted) return;

      if (suggestions.isEmpty) {
        _snack(
          'No receipt details recognized. Enter the fill-up manually.',
        );
        return;
      }

      setState(() {
        final o = suggestions.odometerKm?.value;
        final l = suggestions.litres?.value;
        final c = suggestions.cost?.value;
        if (o != null) _odometerCtrl.text = '$o';
        if (l != null) _litresCtrl.text = _trimNum(l);
        if (c != null) _costCtrl.text = _trimNum(c);
        // Date pre-fills the saved timestamp; tank-full is NEVER auto-set from
        // the gauge hint (D206-15) — the rider confirms it.
        if (suggestions.date?.value != null) {
          _ocrDate = suggestions.date!.value;
        }
        _ocrPopulated = true;
      });
      _snack('Filled from receipt — review and save.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Local bike selector. Lists ONLY eligible (non-sold) bikes through the
  /// shared [availableBikes] filter — the same enforcement point as the
  /// dashboard selector. Picking one only changes [_selectedBikeId] for
  /// THIS fill-up — the persisted default is never written here.
  Future<void> _showBikeSelector() async {
    final eligible = _eligibleBikes;
    if (widget.bikes == null || widget.bikes!.isEmpty) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Select bike',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            Flexible(
              child: eligible.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No active bikes available.',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final bike in eligible)
                          ListTile(
                            title: Text(
                              _bikeLabel(bike.bikeId),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: bike.bikeId == widget.defaultBikeId
                                ? const Text('Default')
                                : null,
                            trailing: bike.bikeId == _effectiveBikeId
                                ? const Icon(Icons.check)
                                : const Icon(Icons.chevron_right),
                            onTap: () =>
                                Navigator.of(sheetContext).pop(bike.bikeId),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _selectedBikeId = selected);
  }

  /// Explicit confirmation, then exactly one FillUpRepository.create(). The
  /// callback seam inside create() fires the debounced outbound drain (T-201).
  Future<void> _confirmAndSave(BuildContext context, String bikeId) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Confirm fill-up'),
            content: Text(
              'Bike: ${_bikeLabel(bikeId)}\n'
              'Odometer: ${_odometer!} km\n'
              'Litres: ${_litres!.toStringAsFixed(2)}\n'
              'Cost: ${_cost == null ? '—' : '₹${_trimNum(_cost!)}'}\n'
              'Full tank: ${_isFullTank ? 'yes' : 'no'}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Save'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    setState(() {
      _busy = true;
      _ocrPopulated = false;
    });
    try {
      await ref
          .read(fillUpRepositoryProvider)
          .create(
            fillUp: FillUp(
              id: const Uuid().v4(),
              timestamp: _ocrDate ?? DateTime.now(),
              litres: _litres!,
              odometerKm: _odometer!,
              isFullTank: _isFullTank,
              odometerWasReset: _odometerWasReset,
              costInr: _cost,
            ),
            bikeId: bikeId,
            ownerUid: widget.uid,
          );
      if (!context.mounted) return;
      _snack('Fill-up saved — it will sync when back online.');
      if (!context.mounted) return;
      // True signals callers to refresh fuel sections; cancel/back paths
      // below return no result. Never true on failed saves (we returned).
      Navigator.maybePop(context, true);
    } catch (e) {
      // Real validation failures (e.g. odometer decreased, T-202) must surface.
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('Could not save: $e');
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  /// "12.0" -> "12", "1200.0" -> "1200", "12.34" -> "12.34". Keeps pre-filled
  /// numeric text tidy without affecting the parsed value.
  static String _trimNum(num n) {
    final s = n.toString();
    if (!s.contains('.')) return s;
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

/// Premium full-width Scan receipt action: dark navy gradient pill with
/// an illuminated amber edge, soft depth shadow plus a restrained yellow
/// glow, amber scanner icon + bold label, and native ink pressed feedback.
/// While busy the pill dims (loading is also announced via snackbars and
/// the receipt banner, matching the pre-existing behavior). The capture
/// callback and busy/disabled behavior are owned by the caller.
class _ScanReceiptButton extends StatelessWidget {
  const _ScanReceiptButton({required this.height, required this.onPressed});

  final double height;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dimmed = onPressed == null;
    final radius = BorderRadius.circular(height / 2);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _FillUpEntryScreenState._scanTop,
                  _FillUpEntryScreenState._scanBottom,
                ],
              ),
              borderRadius: radius,
              border: Border.all(
                color: _FillUpEntryScreenState._accent.withValues(
                  alpha: dimmed ? 0.25 : 0.55,
                ),
                width: 1.25,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
                BoxShadow(
                  color: _FillUpEntryScreenState._accent.withValues(
                    alpha: dimmed ? 0.0 : 0.22,
                  ),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Opacity(
              opacity: dimmed ? 0.55 : 1.0,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.document_scanner_outlined,
                    size: 22,
                    color: _FillUpEntryScreenState._accent,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Scan receipt',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _FillUpEntryScreenState._accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
