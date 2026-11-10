// Bike detail -- the four-tab view opened when a bike is selected from the list.
//
// The "Service & Warranty" tab reuses the existing reminder chain
// (nextServiceReminderProvider) and carries the warranty section as its
// own distinct block -- both live in one tab now, so a rider sees the
// service schedule and the coverage verdict side by side.
//
// The Rides (T-401 Slice 4) and Fuel tab contents are injected by the
// composition root: this feature must never import the rides or the
// fuel feature (Rules.md Section 8), so both tabs arrive as builders
// and default to a truthful placeholder.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/maintenance_providers.dart';
import '../../../../core/bikes/bike_repository.dart';
import '../../domain/models/vehicle_document.dart';
import '../../domain/models/service_record.dart';
import '../../domain/reminder_calculator.dart';
import '../../domain/warranty_status.dart';
import '../../domain/item_costs.dart';
import '../../domain/models/service_interval_rule.dart';
import 'service_entry_screen.dart';
import 'document_entry_screen.dart';

class BikeDetailScreen extends ConsumerWidget {
  const BikeDetailScreen({
    super.key,
    required this.uid,
    required this.bikeId,
    required this.bikeName,
    this.onPurchaseDateSaved,
    this.ridesTabBuilder,
    this.fuelTabBuilder,
  });

  final String uid;
  final String bikeId;
  final String bikeName;

  /// T-315 hook: fired after a purchase date is saved. Wired by the
  /// composition root through BikeListScreen.
  final Future<void> Function()? onPurchaseDateSaved;

  /// T-401 hook: builds the Rides tab content for [bikeId]. Wired by
  /// the composition root (the only place allowed to construct across
  /// features). Null keeps the historical placeholder.
  final Widget Function(String bikeId)? ridesTabBuilder;

  /// Builds the Fuel tab content for [bikeId]. Wired by the composition
  /// root (the only place allowed to construct across features) — the
  /// same shape as the rides seam, because this feature must never
  /// import the fuel feature (Rules.md Section 8). Null keeps the
  /// historical placeholder.
  final Widget Function(String bikeId)? fuelTabBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Live status so the Sell action disappears the moment the bike is
    // sold (T-304 D6). The stream remains the source of truth.
    final bikeAsync = ref.watch(bikeStreamProvider((uid: uid, bikeId: bikeId)));
    final isActive = bikeAsync.valueOrNull?.status == BikeStatus.active;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AppColors.loginBackground,
        appBar: AppBar(
          backgroundColor: AppColors.loginBackground,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          title: Text(
            bikeName,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          actions: [
            if (isActive)
              TextButton(
                onPressed: () => _confirmSell(context, ref),
                child: const Text('Sell'),
              ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Color(0xFF9AA3AB),
            indicatorColor: AppColors.amber,
            indicatorWeight: 3,
            // Slightly tighter than the default 16 so the longer
            // "Service & Warranty" label still fits the strip on a
            // narrow phone without scrolling; the label is never
            // truncated.
            labelPadding: EdgeInsets.symmetric(horizontal: 12),
            dividerColor: Colors.transparent,
            labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            tabs: [
              Tab(text: 'Service & Warranty'),
              Tab(text: 'Document'),
              Tab(text: 'Rides'),
              Tab(text: 'Fuel'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ServiceAndWarrantyTab(
              uid: uid,
              bikeId: bikeId,
              onPurchaseDateSaved: onPurchaseDateSaved,
            ),
            _DocumentsTab(uid: uid, bikeId: bikeId),
            ridesTabBuilder?.call(bikeId) ??
                const _PlaceholderTab(feature: 'Rides'),
            fuelTabBuilder?.call(bikeId) ??
                const _PlaceholderTab(feature: 'Fuel'),
          ],
        ),
      ),
    );
  }

  /// Confirm-then-sell. Selling touches only the bike's `status` field
  /// (T-304 D9/D10: no history is modified or deleted). If this was the
  /// default bike, the composition root shows the D7 resolution prompt
  /// after this screen pops.
  Future<void> _confirmSell(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark bike as sold?'),
        content: const Text(
          'The bike stays in your history with all its records. '
          'This cannot be undone from here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sell'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    // A denied write (rules, offline) must surface instead of leaving the
    // rider on a detail screen whose Sell tap did nothing (T-304 D10:
    // ownership stays enforced; failures stay visible like T-203).
    try {
      await ref.read(bikeRepositoryProvider).markSold(uid: uid, bikeId: bikeId);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't mark the bike as sold. Check connection."),
        ),
      );
      return;
    }
    if (context.mounted) Navigator.of(context).pop();
  }
}

/// Service & Warranty tab -- reuses the existing nextServiceReminderProvider
/// chain and carries the warranty section as a distinct block inside the
/// same tab. The two sections share no state: each keeps its own provider
/// and its own business logic.
class _ServiceAndWarrantyTab extends ConsumerWidget {
  const _ServiceAndWarrantyTab({
    required this.uid,
    required this.bikeId,
    this.onPurchaseDateSaved,
  });

  final String uid;
  final String bikeId;
  final Future<void> Function()? onPurchaseDateSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(
      nextServiceReminderProvider((uid: uid, bikeId: bikeId)),
    );
    final recordsAsync = ref.watch(
      serviceRecordsStreamProvider((uid: uid, bikeId: bikeId)),
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ServiceEntryScreen(uid: uid, bikeId: bikeId),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.amber,
                foregroundColor: AppColors.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Log service'),
            ),
          ),
          const SizedBox(height: 8),
          _PurchaseDateRow(
            uid: uid,
            bikeId: bikeId,
            onSaved: onPurchaseDateSaved,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionTitle('Service'),
                  const SizedBox(height: 8),
                  statusAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Center(
                      child: Text(
                        'Could not load service data.\n$err',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                    data: (status) {
                      if (status is ServiceUnknown) {
                        // T-307: unresolved vehicle or missing reference
                        // rules. Explicit unknown — not an error, not an
                        // empty schedule.
                        return const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Service status unknown.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'This bike could not be matched to our service '
                              'catalog, so no due dates can be computed.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF9AA3AB),
                              ),
                            ),
                          ],
                        );
                      }
                      final reminder = (status as ServiceKnown).reminder;
                      if (reminder == null) {
                        return const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'No upcoming service found.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Either every scheduled service is done, the schedule '
                              'is empty, or a purchase date has not been set for '
                              'this bike yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF9AA3AB),
                              ),
                            ),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!reminder.anchor.fromHistory)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Estimated schedule — based on the purchase '
                                'date, since no service has been logged yet.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF9AA3AB),
                                ),
                              ),
                            ),
                          Text(
                            reminder.scheduleEntry.serviceLabel,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _serviceClassificationDisplay(
                              reminder.scheduleEntry.serviceType,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF9AA3AB),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Service #${reminder.scheduleEntry.serviceNumber}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF9AA3AB),
                            ),
                          ),
                          Text(
                            'Urgency: ${reminder.urgency.name}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF9AA3AB),
                            ),
                          ),
                          Text(
                            'Trigger: ${reminder.triggerReason.name}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF9AA3AB),
                            ),
                          ),
                          if (reminder.kmRemaining != null)
                            Text(
                              'Km remaining: ${reminder.kmRemaining}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF9AA3AB),
                              ),
                            ),
                          if (reminder.daysRemaining != null)
                            Text(
                              'Days remaining: ${reminder.daysRemaining}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF9AA3AB),
                              ),
                            ),
                          const Divider(height: 24, color: Colors.white12),
                          Text(
                            'Maintenance items:',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          ...reminder.scheduleEntry.maintenanceItems.map(
                            (item) => _ItemCostLine(
                              uid: uid,
                              bikeId: bikeId,
                              item: item,
                              records: recordsAsync.valueOrNull ?? const [],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const Divider(height: 24, color: Colors.white12),
                  _WarrantySection(uid: uid, bikeId: bikeId),
                  const Divider(height: 24, color: Colors.white12),
                  _CostSection(uid: uid, bikeId: bikeId),
                  const Divider(height: 24, color: Colors.white12),
                  const _SectionTitle('Service history'),
                  recordsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Could not load service history.\n$err',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                    data: (records) {
                      if (records.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text('No services logged yet.'),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final record in records)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '  • ${record.serviceType} — '
                                '${record.odometerKm} km',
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
        ],
      ),
    );
  }
}

/// Section heading used across the detail tabs. One shared style so the
/// combined "Service & Warranty" tab reads as a sequence of clearly
/// separated sections instead of a single undifferentiated block.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );
  }
}

/// Warranty section (T-308) — coverage verdict, limiting dimension,
/// missed-service risk statement, and the rule's own disclaimer.
///
/// Renders from [warrantyStatusProvider]: unknown stays visually
/// distinct (its own copy, never the covered/exceeded wording), errors
/// propagate as errors. No legal claims are ever rendered here.
class _WarrantySection extends ConsumerWidget {
  const _WarrantySection({required this.uid, required this.bikeId});

  final String uid;
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warrantyAsync = ref.watch(
      warrantyStatusProvider((uid: uid, bikeId: bikeId)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Warranty'),
        warrantyAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Could not load warranty status.\n$err',
              style: const TextStyle(color: Colors.red),
            ),
          ),
          data: (info) {
            final status = info.status;
            final String headline;
            switch (status.coverage) {
              case WarrantyCoverage.within:
                headline = 'Within warranty period';
              case WarrantyCoverage.exceededTime:
                headline = 'Warranty period exceeded (time)';
              case WarrantyCoverage.exceededMileage:
                headline = 'Warranty mileage exceeded';
              case WarrantyCoverage.unknown:
                headline = 'Warranty coverage cannot be determined';
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(headline),
                ),
                if (status.missedServiceRisk)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Service timing may affect warranty eligibility.',
                    ),
                  ),
                if (info.rule?.disclaimerNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      info.rule!.disclaimerNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Cost section (T-308) — the reference cost tier as a coarse label
/// plus the rider's own recorded costs, kept visually and textually
/// distinct. No rupee figure is ever derived from the tier.
class _CostSection extends ConsumerWidget {
  const _CostSection({required this.uid, required this.bikeId});

  final String uid;
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bikeAsync = ref.watch(bikeStreamProvider((uid: uid, bikeId: bikeId)));
    final vehicleId = bikeAsync.valueOrNull?.vehicleId;
    final recordsAsync = ref.watch(
      serviceRecordsStreamProvider((uid: uid, bikeId: bikeId)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Costs'),
        if (vehicleId == null)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Reference cost tier unavailable.'),
          )
        else
          _TierLine(vehicleId: vehicleId),
        recordsAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (records) {
            final costs = [
              for (final record in records)
                if (record.costInr != null) record.costInr!,
            ];
            if (costs.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('No recorded service costs yet.'),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Your recorded costs: ${costs.map((c) => '₹$c').join(', ')}',
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Reference-tier line: reads the rule for one vehicleId. A missing
/// rule renders as unavailable — never a fabricated tier.
class _TierLine extends ConsumerWidget {
  const _TierLine({required this.vehicleId});

  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ruleAsync = ref.watch(serviceIntervalRuleProvider(vehicleId));
    return ruleAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text('Reference cost tier unavailable.'),
      ),
      data: (rule) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          'Reference cost tier (coarse guide, not a price): '
          '${rule.costTier}',
        ),
      ),
    );
  }
}

/// Per-item tier + own-cost line (T-312).
///
/// Renders one schedule item with its reference cost tier (the parent
/// rule's tier — the same value may legitimately repeat across items)
/// plus each matching recorded own cost, listed individually and never
/// summed. A missing rule renders the item without a tier label rather
/// than a fabricated one; items with no matching costs render no cost
/// line (empties live in [_CostSection]).
class _ItemCostLine extends ConsumerWidget {
  const _ItemCostLine({
    required this.uid,
    required this.bikeId,
    required this.item,
    required this.records,
  });

  final String uid;
  final String bikeId;
  final MaintenanceItem item;
  final List<ServiceRecord> records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bikeAsync = ref.watch(
      bikeStreamProvider((uid: uid, bikeId: bikeId)),
    );
    final vehicleId = bikeAsync.valueOrNull?.vehicleId;
    final costs = costsForItem(item: item, records: records);

    Widget line(String? tier) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '  • ${item.item} (${item.action}'
              '${item.itemType != null ? ', ${item.itemType}' : ''})'
              '${tier != null ? ' · Tier: $tier' : ''}',
            ),
          ),
          for (final cost in costs)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('    Your recorded cost: ₹$cost'),
            ),
        ],
      );
    }

    if (vehicleId == null) return line(null);
    final ruleAsync = ref.watch(serviceIntervalRuleProvider(vehicleId));
    return ruleAsync.when(
      loading: () => line(null),
      error: (_, _) => line(null),
      data: (rule) => line(rule.costTier),
    );
  }
}

/// Documents tab (T-311) — local document list plus entry.
/// Expiry status renders from stored dates only, with no network.
class _DocumentsTab extends ConsumerWidget {
  const _DocumentsTab({required this.uid, required this.bikeId});

  final String uid;
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documentsAsync = ref.watch(
      documentsStreamProvider((uid: uid, bikeId: bikeId)),
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DocumentEntryScreen(uid: uid, bikeId: bikeId),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.amber,
                foregroundColor: AppColors.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Add document'),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: documentsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Could not load documents.\n$err',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
              data: (documents) {
                if (documents.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_outlined,
                          color: Color(0xFF9AA3AB),
                          size: 40,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No documents yet.\n\n'
                          'Add insurance, pollution certificate, or '
                          'registration documents for this bike.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF9AA3AB),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final now = DateTime.now();
                return ListView.separated(
                  itemCount: documents.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: Colors.white12),
                  itemBuilder: (context, index) {
                    final document = documents[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.description_outlined,
                            color: AppColors.amber,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '  • ${document.type.label} — ${document.number}\n'
                              '    ${_expiryLine(document, now)}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _expiryLine(VehicleDocument doc, DateTime now) {
    if (doc.isExpired(now)) return 'Expired';
    final days = doc.daysUntilExpiry(now);
    return 'Expires in $days day${days == 1 ? '' : 's'}';
  }
}

/// Purchase-date row (T-314) — capture point for the date the
/// time-based service arithmetic anchors on when no history exists.
///
/// Shows the current value (or Not set), offers Change via the
/// platform date picker and an explicit "I don't know" that stores
/// null. Persists through [BikeRepository.updatePurchaseDate], which
/// writes only that field. Failures surface inline; the stream
/// re-emits on success so every watcher recomputes.
class _PurchaseDateRow extends ConsumerStatefulWidget {
  const _PurchaseDateRow({
    required this.uid,
    required this.bikeId,
    this.onSaved,
  });

  final String uid;
  final String bikeId;
  final Future<void> Function()? onSaved;

  @override
  ConsumerState<_PurchaseDateRow> createState() => _PurchaseDateRowState();
}

class _PurchaseDateRowState extends ConsumerState<_PurchaseDateRow> {
  bool _busy = false;
  String? _error;

  String _label(DateTime? date) {
    if (date == null) return 'Not set';
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pick() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null || !mounted) return;
    await _save(picked);
  }

  Future<void> _save(DateTime? date) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(bikeRepositoryProvider)
          .updatePurchaseDate(
            uid: widget.uid,
            bikeId: widget.bikeId,
            purchaseDate: date,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchase date saved.')),
      );
      // T-315: purchase date moves time anchors — re-evaluate schedules.
      await widget.onSaved?.call();
    } catch (_) {
      // Never expose raw exception text to the rider.
      if (mounted) {
        setState(
          () => _error = 'Could not save the purchase date. '
              'Check connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bikeAsync = ref.watch(
      bikeStreamProvider((uid: widget.uid, bikeId: widget.bikeId)),
    );
    final purchaseDate = bikeAsync.valueOrNull?.purchaseDate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Purchased: ${_label(purchaseDate)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white),
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _pick,
              style: TextButton.styleFrom(foregroundColor: AppColors.amber),
              child: _busy
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Change'),
            ),
            TextButton(
              onPressed: _busy ? null : () => _save(null),
              style: TextButton.styleFrom(foregroundColor: AppColors.amber),
              child: const Text("I don't know"),
            ),
          ],
        ),
        if (_error != null)
          Text(
            _error!,
            style: const TextStyle(color: Colors.red),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}

/// Truthful placeholder for features not yet implemented.
class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({required this.feature});

  final String feature;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.construction_outlined,
            color: Color(0xFF9AA3AB),
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            '$feature\nComing soon.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF9AA3AB)),
          ),
        ],
      ),
    );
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
