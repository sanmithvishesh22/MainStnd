import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../data/vehicle_resolution_service.dart';
import '../../domain/models/vehicle_candidate.dart';
import '../../domain/reminder_calculator.dart';
import '../../domain/vehicle_resolver.dart';
import '../providers/maintenance_providers.dart';

/// TEMP-DEBUG SCREEN — not part of Module 3's real UI.
///
/// Exists only to visually verify nextServiceReminderProvider works
/// end-to-end against real Firestore data (bike -> vehicleId ->
/// serviceIntervalRules + serviceRecords -> computed reminder), since
/// the real Module 3 UI is the teammate's territory per the project's
/// role split ("Teammate: all UI and all data creation").
///
/// A second section does the same job for T-104's vehicle resolver, and is
/// where that ticket's device acceptance runs: a seeded selection resolving to
/// the expected vehicleId, a valid absent selection returning unresolved with
/// no interval or warranty data attached, and the same in airplane mode with
/// the capture surviving offline. It is the smallest extension that can
/// demonstrate all three; T-304 builds the real Add Bike flow.
///
/// Delete this file (and its wiring in main.dart) once that's
/// confirmed working, or once real UI work starts on Module 3.
class MaintenanceDebugScreen extends ConsumerStatefulWidget {
  const MaintenanceDebugScreen({super.key, required this.uid});

  /// The signed-in rider's uid, passed down from `main.dart` rather than
  /// read from the auth feature — see T-111 and the doc comment on
  /// [bikeStreamProvider].
  final String uid;

  @override
  ConsumerState<MaintenanceDebugScreen> createState() =>
      _MaintenanceDebugScreenState();
}

class _MaintenanceDebugScreenState
    extends ConsumerState<MaintenanceDebugScreen> {
  final _bikeIdController = TextEditingController();
  String? _submittedBikeId;

  @override
  void dispose() {
    _bikeIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Defence in depth: even if a route is constructed by mistake, release
    // builds never render developer diagnostics.
    if (!kDebugMode) {
      return const Scaffold(
        body: Center(
          child: Text('Debug tools are not available in release builds.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('[TEMP DEBUG] Reminders')),
      // Scrolls because the resolver section below adds five more fields and
      // a capture list, which overflow a phone screen on their own.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Paste the Firestore document ID of a bike under '
              'users/{yourUid}/bikes/{bikeId} — check the Firestore '
              'console if unsure.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bikeIdController,
              decoration: const InputDecoration(
                labelText: 'bikeId',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _submit,
              child: const Text('Load reminder'),
            ),
            const SizedBox(height: 24),
            if (_submittedBikeId != null)
              _ReminderResult(uid: widget.uid, bikeId: _submittedBikeId!),
            const Divider(height: 40),
            const _ResolverSection(),
          ],
        ),
      ),
    );
  }

  void _submit() {
    final id = _bikeIdController.text.trim();
    if (id.isEmpty) return;
    setState(() => _submittedBikeId = id);
  }
}

class _ReminderResult extends ConsumerWidget {
  const _ReminderResult({required this.uid, required this.bikeId});

  final String uid;
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(
      nextServiceReminderProvider((uid: uid, bikeId: bikeId)),
    );

    return statusAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Card(
        color: Colors.red.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Error: $err', style: const TextStyle(color: Colors.red)),
        ),
      ),
      data: (status) {
        if (status is ServiceUnknown) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Service status unknown — unresolved vehicle or missing '
                'reference rules.',
              ),
            ),
          );
        }
        final reminder = (status as ServiceKnown).reminder;
        if (reminder == null) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No upcoming service found — either every '
                'scheduled service is done, or the schedule is empty.',
              ),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.scheduleEntry.serviceLabel,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  _serviceClassificationDisplay(
                    reminder.scheduleEntry.serviceType,
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text('Service #${reminder.scheduleEntry.serviceNumber}'),
                Text('Urgency: ${reminder.urgency.name}'),
                Text('Trigger: ${reminder.triggerReason.name}'),
                if (reminder.kmRemaining != null)
                  Text('Km remaining: ${reminder.kmRemaining}'),
                if (reminder.daysRemaining != null)
                  Text('Days remaining: ${reminder.daysRemaining}'),
                const Divider(height: 24),
                Text(
                  'Maintenance items:',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                ...reminder.scheduleEntry.maintenanceItems.map(
                  (item) => Text(
                    '  • ${item.item} (${item.action}'
                    '${item.itemType != null ? ', itemType: ${item.itemType}' : ''})',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// T-104 Section 17 -- the device acceptance surface, and nothing more.
///
/// Takes a selection the way a rider would give one, hands it to
/// [VehicleResolutionService] once per button press, and shows exactly what
/// came back: the closed status, the vehicleId when there is one, Section 6's
/// deduplicated displacement options, and every capture on the device. No
/// interval or warranty data is fetched or displayed here, which is how
/// acceptance item 2 -- "attaches no fabricated warranty information" -- is
/// visible rather than asserted.
class _ResolverSection extends ConsumerStatefulWidget {
  const _ResolverSection();

  @override
  ConsumerState<_ResolverSection> createState() => _ResolverSectionState();
}

class _ResolverSectionState extends ConsumerState<_ResolverSection> {
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _variant = TextEditingController();
  final _year = TextEditingController();
  final _displacement = TextEditingController();

  VehicleResolutionOutcome? _outcome;
  String? _error;
  String? _retryResult;
  bool _busy = false;
  List<UnresolvedBikeCaptureRow> _captures = const <UnresolvedBikeCaptureRow>[];

  @override
  void initState() {
    super.initState();
    _year.text = DateTime.now().year.toString();
    // Unawaited on purpose: the capture list is debug output, and initState
    // cannot be async. _reloadCaptures guards its own setState with mounted.
    _reloadCaptures();
  }

  @override
  void dispose() {
    _brand.dispose();
    _model.dispose();
    _variant.dispose();
    _year.dispose();
    _displacement.dispose();
    super.dispose();
  }

  Future<void> _reloadCaptures() async {
    final rows = await ref.read(unresolvedCaptureRepositoryProvider).all();
    if (!mounted) return;
    setState(() => _captures = rows);
  }

  Future<void> _resolve() async {
    setState(() {
      _busy = true;
      _error = null;
      _outcome = null;
      _retryResult = null;
    });
    try {
      final outcome = await ref
          .read(vehicleResolutionServiceProvider)
          .resolveAndCapture(
            VehicleQuery(
              brand: _brand.text,
              model: _model.text,
              variant: _variant.text,
              // An unparseable year is deliberately passed through as one the
              // resolver must reject, rather than silently corrected here.
              selectedYear: int.tryParse(_year.text.trim()) ?? -1,
              selectedDisplacement: _parsedDisplacement(),
            ),
          );
      if (!mounted) return;
      setState(() => _outcome = outcome);
      await _reloadCaptures();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Blank means Section 7's "I don't know" -- null, no filtering. Anything
  /// non-numeric stays non-numeric (0 is not a catalog option), because
  /// Section 7 calls that a dataIntegrityFailure and this screen must show it.
  double? _parsedDisplacement() {
    final text = _displacement.text.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text) ?? 0;
  }

  /// Section 12's retry, driven by a button and never by anything else.
  Future<void> _retry(int captureId) async {
    setState(() {
      _busy = true;
      _error = null;
      _retryResult = null;
    });
    try {
      final resolution = await ref
          .read(vehicleResolutionServiceProvider)
          .retry(captureId);
      if (!mounted) return;
      final id = resolution.vehicleId;
      setState(
        () => _retryResult =
            'retry #$captureId -> ${resolution.status.name}'
            '${id == null ? '' : ' ($id)'}',
      );
      await _reloadCaptures();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '[TEMP DEBUG] Vehicle resolver (T-104)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        const Text(
          'Reads the local catalog only — works in airplane mode. Blank '
          'variant means Standard; blank displacement means '
          '"I don\'t know".',
          style: TextStyle(color: Colors.grey),
        ),
        _field(_brand, 'brand'),
        _field(_model, 'model'),
        _field(_variant, 'variant (blank = Standard)'),
        _field(_year, 'selectedYear', keyboard: TextInputType.number),
        _field(
          _displacement,
          'displacement cc (blank = I don\'t know)',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _busy ? null : _resolve,
          child: const Text('Resolve'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text('Error: $_error', style: const TextStyle(color: Colors.red)),
        ],
        if (_retryResult != null) ...[
          const SizedBox(height: 8),
          Text(_retryResult!),
        ],
        if (_outcome != null) ...[
          const SizedBox(height: 12),
          _OutcomeCard(
            outcome: _outcome!,
            offerDontKnow: ref
                .watch(vehicleResolverProvider)
                .offerDontKnow(_outcome!.displacementOptions),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Stored captures (${_captures.length})',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (_captures.isEmpty)
          const Text('none', style: TextStyle(color: Colors.grey)),
        ..._captures.map(_captureTile),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _captureTile(UnresolvedBikeCaptureRow row) {
    final unresolved = row.status == captureStatusUnresolved;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('#${row.id}  ${row.status}'),
            Text('${row.brand} ${row.model} — ${row.variant}'),
            if (row.requestedVariant != null)
              Text('requested variant: ${row.requestedVariant}'),
            Text('year: ${row.selectedYear}'),
            Text('displacement: ${row.displacement ?? "I don't know"}'),
            Text('vehicleId: ${row.vehicleId ?? "— (none, as required)"}'),
            if (row.resolvedAt != null) Text('resolvedAt: ${row.resolvedAt}'),
            if (unresolved)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _busy ? null : () => _retry(row.id),
                  child: const Text('Retry this capture'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The whole public result, shown verbatim. Three statuses, one optional
/// vehicleId, one optional capture id -- there is nothing else to show, which
/// is Section 9's closed contract made visible.
class _OutcomeCard extends StatelessWidget {
  const _OutcomeCard({required this.outcome, required this.offerDontKnow});

  final VehicleResolutionOutcome outcome;
  final bool offerDontKnow;

  @override
  Widget build(BuildContext context) {
    final resolution = outcome.resolution;
    return Card(
      color: resolution.isResolved
          ? Colors.green.shade50
          : Colors.amber.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'status: ${resolution.status.name}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text('vehicleId: ${resolution.vehicleId ?? "— (none)"}'),
            Text('capture written: ${outcome.captureId ?? "no"}'),
            const SizedBox(height: 8),
            Text('displacement options: ${_optionsLabel()}'),
          ],
        ),
      ),
    );
  }

  String _optionsLabel() {
    final groups = outcome.displacementOptions;
    if (groups.isEmpty) return 'none — step skipped';
    final shown = groups
        .map((DisplacementGroup g) => '${g.representative} cc ${g.values}')
        .join(' | ');
    return offerDontKnow ? '$shown | "I don\'t know"' : shown;
  }
}

/// Displays the brand-supplied service classification for a schedule entry.
///
/// `free` → "Free", `paid` → "Paid", null/unknown → "Not classified".
/// Never invents Free or Paid for a missing or invalid configured type.
String _serviceClassificationDisplay(String? serviceType) {
  switch (serviceType) {
    case 'free':
      return 'Free';
    case 'paid':
      return 'Paid';
    default:
      return 'Not classified';
  }
}
