// Fuel tab for the bike detail screen: the bike's fill-ups over a
// selectable ROLLING period.
//
// Injected into the bike detail screen through the `fuelTabBuilder`
// seam (the same shape as the T-401 rides seam): the maintenance
// feature never imports the fuel feature, so the composition root builds
// this tab and hands it over.
//
// The data path is the fuel feature's own repository read
// ([FillUpRepository.readByBikeNewestFirst]) and the summary is the same
// [MonthSummaryCard] the dashboard and the Fill-up History screen use,
// fed by the same aggregation helper ([fuelTotals]) over the same
// filtered records the list shows. One card, one aggregation, one
// ordering.
//
// The period is a rolling window anchored to the current instant — not
// the calendar month the dashboard and the history screen use.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/fuel_period.dart';
import '../../domain/models/fill_up.dart';
import '../providers/fuel_providers.dart';
import 'fill_up_history_screen.dart';

// Muted text tone, same family as the history screen.
const _muted = Color(0xFFB4BDC7);

/// The bike's fuel history over a selectable rolling period.
class FuelTab extends ConsumerStatefulWidget {
  const FuelTab({super.key, required this.bikeId, this.clock});

  /// The bike whose fill-ups are shown.
  final String bikeId;

  /// Clock for the rolling window. Null uses the wall clock; tests inject
  /// a fixed instant so the window and the totals are deterministic.
  final DateTime Function()? clock;

  @override
  ConsumerState<FuelTab> createState() => _FuelTabState();
}

class _FuelTabState extends ConsumerState<FuelTab> {
  /// The selected range. Always starts at [FuelPeriod.oneMonth].
  FuelPeriod _period = FuelPeriod.oneMonth;

  late Future<List<FillUp>> _future;

  /// The tab controller of the hosting bike detail screen, when there is
  /// one. Used to give the tab a fresh start (default filter, fresh
  /// read) whenever the rider comes back to it.
  TabController? _tabs;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _future = _read();
  }

  Future<List<FillUp>> _read() => ref
      .read(fillUpRepositoryProvider)
      .readByBikeNewestFirst(widget.bikeId);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.maybeOf(context);
    if (controller != null && !identical(controller, _tabs)) {
      _tabs?.removeListener(_onTabChanged);
      _tabs = controller;
      _tabIndex = controller.index;
      controller.addListener(_onTabChanged);
    }
  }

  @override
  void dispose() {
    _tabs?.removeListener(_onTabChanged);
    super.dispose();
  }

  /// Moving between tabs ends the current view of this tab: the filter
  /// returns to its default and the records are read again, so the tab
  /// always opens on "1 Month" and a fill-up saved elsewhere is in the
  /// list when the rider comes back.
  void _onTabChanged() {
    final controller = _tabs;
    if (controller == null) return;
    if (controller.index == _tabIndex) return;
    _tabIndex = controller.index;
    setState(() {
      _period = FuelPeriod.oneMonth;
      _future = _read();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<FillUp>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text('Could not load fill-ups.\n${snapshot.error}'),
          );
        }
        final all = snapshot.data ?? const <FillUp>[];
        // One instant for the window and the totals: the list and the
        // card can never describe different periods.
        final now = widget.clock?.call() ?? DateTime.now();
        final visible = fillUpsInPeriod(all, _period, now: now);
        final totals = fuelTotals(visible);

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PeriodSelector(
                period: _period,
                onChanged: (period) => setState(() => _period = period),
              ),
              const SizedBox(height: 12),
              MonthSummaryCard(
                periodLabel: _period.periodLabel,
                litres: totals.litres,
                cost: totals.cost,
                compact: true,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: visible.isEmpty
                    ? const Center(
                        child: Text(
                          'No fill-ups in this period.',
                          style: TextStyle(fontSize: 14, color: _muted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, index) =>
                            FillUpHistoryRow(fillUp: visible[index]),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The rolling-period picker. A plain dropdown on the tab's background:
/// the amber arrow and the amber-edged shell mark it as the one control
/// on the tab, without adding a card the rest of the screen does not
/// have.
class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.period, required this.onChanged});

  final FuelPeriod period;
  final ValueChanged<FuelPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text(
          'PERIOD',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: _muted,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.coal,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<FuelPeriod>(
                value: period,
                isExpanded: true,
                dropdownColor: AppColors.coal,
                borderRadius: BorderRadius.circular(14),
                iconEnabledColor: AppColors.amber,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
                items: [
                  for (final option in FuelPeriod.values)
                    DropdownMenuItem(
                      value: option,
                      child: Text(option.optionLabel),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onChanged(value);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
