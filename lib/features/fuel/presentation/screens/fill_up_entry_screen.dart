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
      _selectedBikeId =
          effectiveActiveBikeId(bikes: bikes, defaultBikeId: widget.defaultBikeId);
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

  @override
  void dispose() {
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
      appBar: AppBar(
        title: const Text('New fill-up'),
      ),
      body: _buildForm(context, _effectiveBikeId),
    );
  }

  Widget _buildForm(BuildContext context, String bikeId) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_showSelector) ...[
          const Text(
            'Bike',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: _busy ? null : _showBikeSelector,
            child: InputDecorator(
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.arrow_drop_down),
              ),
              child: Text(
                _bikeLabel(_effectiveBikeId),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_showSelector && _selectedBikeId == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'No active bike available. Sold bikes cannot take fill-ups.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ),
        if (_ocrPopulated)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, size: 16, color: Colors.grey),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Filled from receipt — please review.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _scan,
          icon: const Icon(Icons.document_scanner_outlined),
          label: const Text('Scan receipt'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Optional: fill the fields from a receipt photo. You can edit '
          'anything before saving.',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('odometerField'),
          controller: _odometerCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Odometer (km)',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('litresField'),
          controller: _litresCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Litres',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('costField'),
          controller: _costCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Cost (₹, optional)',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Full tank'),
          subtitle: const Text('Mileage is averaged across consecutive fill-ups'),
          value: _isFullTank,
          onChanged: (v) => setState(() => _isFullTank = v),
        ),
        SwitchListTile(
          title: const Text('Odometer was reset'),
          subtitle: const Text('Allow a reading lower than the previous one'),
          value: _odometerWasReset,
          onChanged: (v) => setState(() => _odometerWasReset = v),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: (_canSave && !_busy)
              ? () => _confirmAndSave(context, bikeId)
              : null,
          child: const Text('Save fill-up'),
        ),
      ],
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
