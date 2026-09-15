// T-206 / Phase 2 — minimal fill-up entry screen.
//
// The smallest production-appropriate UI that drives the already-shipped
// contracts end to end, without redesigning the fuel module or touching any
// data / sync / OCR contract:
//   * T-201  FillUpRepository.create() — persists locally, enqueues the sync
//            row, and fires the debounced outbound drain (D4 seam) on commit.
//   * T-202  MileageCalculator — full-tank-to-full-tank km/L, over the local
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

import '../../domain/mileage_calculator.dart';
import '../../domain/models/fill_up.dart';
import '../../domain/ocr/ocr_suggestions.dart';
import '../providers/fuel_providers.dart';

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
  const FillUpEntryScreen({super.key, required this.uid, required this.bikeId});

  final String uid;

  /// The target bike, resolved by the composition root (main.dart) from the
  /// rider's bikes + default bike. The fuel feature never reads Auth or
  /// Maintenance providers (Rules.md Section 8): cross-feature composition
  /// lives in main.dart, which already guarantees a non-empty bike list here.
  final String bikeId;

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

  bool get _canSave => (_litres ?? 0) > 0 && (_odometer ?? -1) >= 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New fill-up'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calculate),
            tooltip: 'Mileage history',
            onPressed: () => _showMileage(context),
          ),
        ],
      ),
      body: _buildForm(context, widget.bikeId),
    );
  }

  Widget _buildForm(BuildContext context, String bikeId) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
          subtitle: const Text('Mileage is computed between full tanks only'),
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
  Future<void> _scan() async {
    setState(() => _busy = true);
    try {
      final pick = ref.read(receiptImagePickerProvider);
      String? path;
      try {
        path = await pick();
      } catch (_) {
        path = null; // picker/platform failure -> fall back to manual entry
      }
      if (path == null) return;

      final suggestions = await ref
          .read(fuelOcrServiceProvider)
          .processPhoto(imagePath: path, type: FuelPhotoType.receipt);
      if (!mounted) return;

      if (suggestions.isEmpty) {
        _snack('No details detected — enter the fill-up manually.');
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
        if (suggestions.date?.value != null) _ocrDate = suggestions.date!.value;
      });
      _snack('Filled from receipt — review and save.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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

    setState(() => _busy = true);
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
      Navigator.maybePop(context);
    } catch (e) {
      // Real validation failures (e.g. odometer decreased, T-202) must surface.
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('Could not save: $e');
    }
  }

  Future<void> _showMileage(BuildContext context) async {
    final repo = ref.read(fillUpRepositoryProvider);
    const calc = MileageCalculator();
    final fillUps = await repo.readByBike(widget.bikeId);
    if (!mounted) return;
    final latest = calc.latestKmPerLitre(fillUps);
    final intervals = calc.intervals(fillUps);
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Mileage (full-to-full)'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                latest != null
                    ? '${latest.toStringAsFixed(2)} km/L (latest)'
                    : 'Log two full tanks to compute mileage.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final i in intervals)
                Text(
                  '${i.startOdometerKm}–${i.endOdometerKm} km: '
                  '${i.kmPerLitre.toStringAsFixed(2)} km/L',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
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
