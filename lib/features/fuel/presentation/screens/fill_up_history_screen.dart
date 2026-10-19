// Fill-up history for a single bike, in the MainStnd premium card language
// (same navy gradients, blue-grey edges, and amber accents as the New
// Fill-up screen).
//
// Reads the existing per-bike query
// ([FillUpRepository.readByBikeNewestFirst], event timestamp descending with
// stable id tie-break) and shows the CURRENT CALENDAR MONTH of it only:
// the first instant of the month inclusive to the first instant of the next
// month exclusive, in local time. The active bike is resolved by the caller
// (dashboard); this screen never selects, switches, or queries across bikes.
//
// The monthly summary is computed live from the same filtered records shown
// below — the same collection, the same window — so litres and cost always
// match the rows on screen. No new providers, no new queries, no invented
// values.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/bikes/bike_repository.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/fuel_period.dart';
import '../../domain/models/fill_up.dart';
import '../providers/fuel_providers.dart';
import 'fill_up_entry_screen.dart';

// Screen-local tokens (same hue family as the New Fill-up screen): the fuel
// feature keeps its own screen-local styling and never imports auth UI.
const _background = AppColors.loginBackground;

/// Subtle vertical tonal variation over the flat brand blue.
const _bgTop = Color(0xFF4E6C95);
const _bgBottom = Color(0xFF3D5879);
const _primaryText = Colors.white;
const _muted = Color(0xFFB4BDC7);
const _accent = AppColors.amber;

/// Card gradient: deep navy/charcoal-blue.
const _cardTop = Color(0xFF373E4D);
const _cardBottom = Color(0xFF2E3440);

/// Compact AppBar height: trims header whitespace while keeping the
/// 48px back-button touch target intact. Also anchors the list top
/// clearance below.
const _barHeight = 48.0;

/// Fine blue-grey edge used on cards.
const _edge = Color(0xFF6B87AD);

/// Full uppercase month names for the summary label. Computed from
/// [DateTime.now] at build time — never hardcoded to a specific month.
const monthNames = <String>[
  'JANUARY',
  'FEBRUARY',
  'MARCH',
  'APRIL',
  'MAY',
  'JUNE',
  'JULY',
  'AUGUST',
  'SEPTEMBER',
  'OCTOBER',
  'NOVEMBER',
  'DECEMBER',
];

class FillUpHistoryScreen extends ConsumerStatefulWidget {
  const FillUpHistoryScreen({
    super.key,
    required this.uid,
    required this.bikeId,
    this.bikes,
    this.defaultBikeId,
  });

  /// Owner uid, carried for parity with [FillUpEntryScreen]. Not used for
  /// querying: reads are bike-scoped, never user-scoped.
  final String uid;

  /// The active/default bike whose history is shown. Every displayed
  /// fill-up belongs to this bike.
  final String bikeId;

  /// Optional rider bikes, used only to label the displayed bike
  /// (registration first, else catalog vehicle id — the same fallback the
  /// entry screen uses). Null keeps the historical behavior with no label
  /// row. Never written here; selection stays with the caller.
  final List<Bike>? bikes;

  /// The persisted default, used only to mark the default row in the label.
  /// Never written here.
  final String? defaultBikeId;

  @override
  ConsumerState<FillUpHistoryScreen> createState() =>
      _FillUpHistoryScreenState();
}

class _FillUpHistoryScreenState extends ConsumerState<FillUpHistoryScreen> {
  late Future<List<FillUp>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(fillUpRepositoryProvider).readByBikeNewestFirst(widget.bikeId);
  }

  /// Display label for the shown bike, or null when the bikes list was not
  /// supplied or no longer contains it. Real data only — never invented.
  String? _bikeLabel() {
    final bikes = widget.bikes;
    if (bikes == null) return null;
    for (final bike in bikes) {
      if (bike.bikeId == widget.bikeId) {
        final reg = bike.registrationNumber;
        if (reg != null && reg.isNotEmpty) return reg;
        return bike.vehicleId;
      }
    }
    return null;
  }

  /// Opens the existing New Fill-up screen for this bike (same route and
  /// parameters the dashboard uses) and refreshes the list when a save
  /// returns true — the dashboard's reload pattern. Cancel pops back with
  /// no change.
  Future<void> _openEntry() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FillUpEntryScreen(
          uid: widget.uid,
          bikeId: widget.bikeId,
          bikes: widget.bikes,
          defaultBikeId: widget.defaultBikeId,
        ),
      ),
    );
    if (!mounted) return;
    if (saved == true) {
      setState(() {
        _future = ref.read(fillUpRepositoryProvider).readByBikeNewestFirst(widget.bikeId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      // The backdrop gradient + fuel art extend behind the AppBar so the
      // header blends into one continuous screen. The bar itself stays
      // transparent with the default back button preserved.
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: _primaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: _barHeight,
        title: const Text(
          'Fill-up History',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ),
      // Dashboard-style amber + button: opens New Fill-up for this bike.
      // endFloat keeps it above the navigation bar on the safe area.
      floatingActionButton: _AddFillUpFab(onPressed: _openEntry),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Stack(
        children: [
          // Full-bleed backdrop: tonal gradient + static fuel art behind
          // everything (decorative only; never interactive).
          const Positioned.fill(child: _FuelBackdrop()),
          SafeArea(
            child: FutureBuilder<List<FillUp>>(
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
                final fillUps = snapshot.data ?? const <FillUp>[];
                return _HistoryBody(fillUps: fillUps, bikeLabel: _bikeLabel());
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating + button: the dashboard action-button design (56px amber
/// circle, amber glow) with one job — opening New Fill-up. The Login
/// screen has no plus button, so the dashboard control is the app's
/// reference. Scaffold endFloat + SafeArea keep it above the nav bar.
class _AddFillUpFab extends StatelessWidget {
  const _AddFillUpFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: _accent,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: _accent.withValues(alpha: 0.4),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Icon(Icons.add, color: AppColors.ink, size: 30),
      ),
    );
  }
}

/// Non-interactive backdrop: deep-blue gradient with faint fuel-station
/// line art (pump silhouette, gauge, arcs, rings, droplets — the hose
/// lives in the summary card now). Purely static painting — no animation
/// controllers, so widget tests that pump-and-settle are unaffected.
class _FuelBackdrop extends StatelessWidget {
  const _FuelBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: const CustomPaint(painter: _FuelBackdropPainter()),
      ),
    );
  }
}

/// Start of the local calendar month that contains [at] (inclusive).
///
/// Normalized to local time first, so a UTC "now" still resolves to the
/// rider's own month. `DateTime` normalizes an out-of-range month, so
/// December rolls into January of the next year on its own.
DateTime monthStart(DateTime at) {
  final local = at.toLocal();
  return DateTime(local.year, local.month, 1);
}

/// Start of the local calendar month AFTER the one containing [at]
/// (exclusive upper bound of that month).
///
/// December → January of the next year; January → February of the same
/// year. The pair [monthStart]/[nextMonthStart] is the calendar window
/// every month-scoped read uses: start inclusive, next month exclusive.
DateTime nextMonthStart(DateTime at) {
  final local = at.toLocal();
  return DateTime(local.year, local.month + 1, 1);
}

/// Fill-ups whose recorded date falls inside the current calendar month
/// (local time), newest first.
///
/// The window is the calendar month, never a rolling window: from the
/// first instant of the month (inclusive) to the first instant of the
/// next month (exclusive). A record from the previous month, the same
/// month of the previous year, or the next month is never included.
///
/// Ordering is by event timestamp descending, with the id descending as
/// the tie-break for equal timestamps — the same deterministic order the
/// per-bike query uses ([FillUpRepository.readByBikeNewestFirst]), so the
/// visible list keeps that order no matter how the input was assembled.
List<FillUp> thisMonthFillUps(List<FillUp> all, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final start = monthStart(at);
  final end = nextMonthStart(at);
  final month = <FillUp>[
    for (final fillUp in all)
      if (!_isBefore(fillUp.timestamp, start) && _isBefore(fillUp.timestamp, end))
        fillUp,
  ];
  month.sort(compareFillUpsNewestFirst);
  return month;
}

/// True when [timestamp] is strictly before [boundary] in local time.
bool _isBefore(DateTime timestamp, DateTime boundary) =>
    timestamp.toLocal().isBefore(boundary);

/// Current-calendar-month totals over [fillUps]: litres always sum
/// (required field); costs skip nulls, and [cost] is null when no record
/// in range has one — never a fabricated zero.
///
/// Aggregates exactly the records the history list shows: the same
/// [thisMonthFillUps] window, so the card can never disagree with the
/// rows beneath it. The summing itself is [fuelTotals] — the one
/// aggregation path the dashboard, this screen, and the bike detail
/// Fuel tab all share.
({double litres, double? cost}) monthFuelSummary(
  List<FillUp> fillUps, {
  DateTime? now,
}) => fuelTotals(thisMonthFillUps(fillUps, now: now));

/// Loaded content: subtitle, current-month summary, optional bike label,
/// then the newest-first rows of the CURRENT CALENDAR MONTH (or the
/// matching empty state). Pure layout over the snapshot records — the
/// summary and the rows are computed from one and the same filtered
/// collection, so they can never disagree.
class _HistoryBody extends StatelessWidget {
  const _HistoryBody({required this.fillUps, required this.bikeLabel});

  final List<FillUp> fillUps;
  final String? bikeLabel;

  @override
  Widget build(BuildContext context) {
    // One "now" for both the window and the totals: the card and the rows
    // always describe the same month, even across a midnight boundary.
    final now = DateTime.now();
    final month = thisMonthFillUps(fillUps, now: now);
    final totals = monthFuelSummary(fillUps, now: now);

    return ListView(
      // Top clearance matches the compact AppBar overlaying the body;
      // bottom clearance keeps the last row clear of the floating button.
      padding: const EdgeInsets.fromLTRB(16, _barHeight + 4, 16, 88),
      children: [
        const Text(
          'Your fuel stops, all in one place.',
          style: TextStyle(fontSize: 14, color: _muted),
        ),
        const SizedBox(height: 8),
        MonthSummaryCard(
          monthName: monthNames[now.month - 1],
          litres: totals.litres,
          cost: totals.cost,
          compact: true,
        ),
        if (bikeLabel != null) ...[
          const SizedBox(height: 10),
          _BikeChip(label: bikeLabel!),
        ],
        if (fillUps.isEmpty) ...[
          const SizedBox(height: 12),
          _EmptyCard(
            icon: Icons.local_gas_station_outlined,
            message: 'No fill-ups yet for this bike.',
          ),
        ] else ...[
          if (month.isEmpty) ...[
            const SizedBox(height: 12),
            _EmptyCard(
              icon: Icons.calendar_today_outlined,
              message: 'No fill-ups this month yet.',
            ),
          ],
          const SizedBox(height: 12),
          for (final fillUp in month) FillUpHistoryRow(fillUp: fillUp),
        ],
      ],
    );
  }
}

/// Current-month summary card, shared by the Fill-up History screen and
/// the Home Dashboard (same design, gradients, hose art, and month math
/// in both places).
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({
    super.key,
    this.monthName,
    required this.litres,
    required this.cost,
    this.periodLabel,
    this.compact = false,
    this.onTap,
    this.mileageValue,
    this.mileageUnit,
  }) : assert(
          monthName != null || periodLabel != null,
          'The card needs a month name or a period label for its heading.',
        );

  /// Calendar month shown in the heading ('THIS MONTH · OCTOBER').
  /// Null when [periodLabel] carries the heading instead.
  final String? monthName;

  /// Heading for a non-calendar period ('LAST 3 MONTHS'). When set it
  /// replaces the default 'THIS MONTH · MONTH-NAME' heading — the bike
  /// detail Fuel tab filters on a rolling window, so its heading must
  /// name that window and not the calendar month.
  final String? periodLabel;

  final double litres;
  final double? cost;

  /// Optional third metric (dashboard average mileage): the column,
  /// including its divider, is omitted entirely when null.
  final String? mileageValue;
  final String? mileageUnit;

  /// Compact variant: tighter padding and smaller figures, same
  /// gradients/border/hose art.
  final bool compact;

  /// When given, the whole card becomes a button. Null keeps it static.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_cardTop, _cardBottom],
        ),
        borderRadius: BorderRadius.circular(22),
        // Thin yellow edge per the reference: the summary is the hero card.
        border: Border.all(color: _accent.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Decorative hose in the upper-right corner: fully inside the
            // card (never clipped by the edge), behind the content. Kept
            // compact so text keeps a clear channel on narrow cards.
            const Positioned(
              top: 0,
              right: 0,
              child: IgnorePointer(
                child: CustomPaint(
                  size: Size(104, 80),
                  painter: _SummaryHosePainter(),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 76),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            periodLabel ?? 'THIS MONTH · $monthName',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: _muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Fuel Summary',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: compact ? 18 : 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: _primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.water_drop_outlined,
                                  color: _accent,
                                  size: 16,
                                ),
                                SizedBox(width: 6),
                                Expanded(
                                  child: FittedBox(
                                    alignment: Alignment.centerLeft,
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'TOTAL FUEL ADDED',
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: _muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${litres.toStringAsFixed(2)} L',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: compact ? 20 : 22,
                                  fontWeight: FontWeight.w800,
                                  color: _accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 48,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.currency_rupee,
                                  color: _accent,
                                  size: 16,
                                ),
                                SizedBox(width: 6),
                                Expanded(
                                  child: FittedBox(
                                    alignment: Alignment.centerLeft,
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'TOTAL COST',
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: _muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                cost == null ? '—' : formatFuelCost(cost!),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: compact ? 20 : 22,
                                  fontWeight: FontWeight.w800,
                                  color: _accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (mileageValue != null) ...[
                        Container(
                          width: 1,
                          height: 48,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.speed_outlined,
                                    color: _accent,
                                    size: 16,
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: FittedBox(
                                      alignment: Alignment.centerLeft,
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'AVERAGE MILEAGE',
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                          color: _muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                alignment: Alignment.centerLeft,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  mileageUnit != null && mileageUnit!.isNotEmpty
                                      ? '${mileageValue!} ${mileageUnit!}'
                                      : mileageValue!,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: compact ? 20 : 22,
                                    fontWeight: FontWeight.w800,
                                    color: _accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

/// Compact bike label chip. Rendered only when the caller supplied bikes
/// and the shown bike resolves to a real label.
class _BikeChip extends StatelessWidget {
  const _BikeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cardTop, _cardBottom],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _edge.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.two_wheeler, color: _accent, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Centered icon + message state. No fake entries, ever.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      decoration: BoxDecoration(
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
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.graphite.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _accent, size: 26),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: _muted),
          ),
        ],
      ),
    );
  }
}

/// One newest-first history row. Keeps the established display contracts:
/// local `d/m/yyyy` date, `X.XX L @ Y km` detail line, `Full tank` /
/// `Partial` marker — all from the real record, in newest-first order.
///
/// Shared with the bike detail Fuel tab, so both surfaces render a
/// fill-up the same way.
class FillUpHistoryRow extends StatelessWidget {
  const FillUpHistoryRow({super.key, required this.fillUp});

  final FillUp fillUp;

  @override
  Widget build(BuildContext context) {
    final local = fillUp.timestamp.toLocal();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_cardTop, _cardBottom],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _edge.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.graphite.withValues(alpha: 0.5),
              border: Border.all(color: _edge.withValues(alpha: 0.5)),
            ),
            child: Center(child: _FuelTypeIcon(isFullTank: fillUp.isFullTank)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${local.day}/${local.month}/${local.year}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.water_drop_outlined,
                      color: _muted,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${fillUp.litres.toStringAsFixed(2)} L',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _primaryText,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 18,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: Colors.white.withValues(alpha: 0.25),
                    ),
                    const Icon(Icons.currency_rupee, color: _muted, size: 14),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        fillUp.costInr == null
                            ? '—'
                            : formatFuelCost(fillUp.costInr!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.speed, color: _muted, size: 14),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Odometer: ${fillUp.odometerKm} km'
                        '${fillUp.odometerWasReset ? ' • Reset' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _StatusPill(isFullTank: fillUp.isFullTank),
        ],
      ),
    );
  }
}

/// Fuel-pump icon colored by the SAVED fill-up type ([FillUp.isFullTank],
/// never inferred): full amber for full-tank, bottom-half amber over muted
/// for partial — same silhouette via a bottom-anchored half-height clip, so
/// the fill reads bottom-to-top on every row.
///
/// The [Stack] itself is bottom-anchored: without
/// `alignment: Alignment.bottomCenter` the clipped amber box (half height)
/// docks to the Stack's top-left and the pump's bottom-half glyph renders
/// at the top. Both the Stack and the inner [Align] must use
/// [Alignment.bottomCenter] so the liquid level rises from the bottom.
class _FuelTypeIcon extends StatelessWidget {
  const _FuelTypeIcon({required this.isFullTank});

  final bool isFullTank;

  @override
  Widget build(BuildContext context) {
    return FuelPumpFillIcon(fillFraction: fuelPumpFillFraction(isFullTank));
  }
}

/// Existing discrete level mapping, preserved: the app stores only
/// [FillUp.isFullTank] (bool), so a saved full-tank maps to a full fill
/// (`1.0`) and a saved partial maps to a half fill (`0.5`). No new
/// percentage is computed from litres/odometer; this only documents the
/// bool-to-fraction contract the icon renders.
@visibleForTesting
double fuelPumpFillFraction(bool isFullTank) => isFullTank ? 1.0 : 0.5;

/// Clamps a normalized fill fraction to the renderable range without
/// mutating persisted data. Values below 0 show no liquid, above 1 show
/// a full tank.
@visibleForTesting
double clampFuelFillFraction(double fraction) =>
    fraction.clamp(0.0, 1.0).toDouble();

/// Fuel-pump icon with a bottom-up liquid level.
///
/// Renders the same `Icons.local_gas_station` silhouette twice: a muted
/// base and an amber overlay clipped to the bottom `fillFraction` of the
/// icon bounds. Because the overlay is the same glyph (not a rectangle
/// fill), the yellow never leaks outside the pump outline, nozzle, hose,
/// or circular container — the 52px circle, icon size (26px), colors,
/// and placement are owned by the caller and untouched here.
///
/// Mapping (fraction `p` in 0..1, clamped):
/// * `p = 0`: no amber visible.
/// * `p = 0.25/0.5/0.75`: bottom quarter/half/three-quarters amber with
///   a horizontal top edge.
/// * `p = 1`: fully amber.
@visibleForTesting
class FuelPumpFillIcon extends StatelessWidget {
  const FuelPumpFillIcon({super.key, required this.fillFraction, this.size = 26.0});

  /// Normalized liquid level in the range 0..1 (clamped at build time).
  final double fillFraction;

  /// Icon edge length. Defaults to the history row's 26px pump glyph.
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = clampFuelFillFraction(fillFraction);
    final full = Icon(Icons.local_gas_station, color: _accent, size: size);
    final muted = Icon(Icons.local_gas_station, color: _muted, size: size);
    if (p <= 0.0) return muted;
    if (p >= 1.0) return full;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        // Anchors the half-height clipped overlay to the bottom of the
        // 26x26 icon bounds so the liquid level rises bottom-up. The
        // default Stack alignment (topStart) would dock it at the top.
        alignment: Alignment.bottomCenter,
        children: [
          muted,
          ClipRect(
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: p,
              child: full,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact status pill reflecting the SAVED fill-up type: green dot for
/// full-tank, blue dot for partial. Display only — no navigation exists
/// behind it, so it is intentionally not a button.
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.isFullTank});

  final bool isFullTank;

  @override
  Widget build(BuildContext context) {
    const dot = 8.0;
    final color = isFullTank
        ? const Color(0xFF4ADE80)
        : const Color(0xFF60A5FA);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 6),
          Text(
            isFullTank ? 'Full tank' : 'Partial',
            maxLines: 1,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
        ],
      ),
    );
  }
}

/// `₹4,365.00`: thousands separators on the integer part, two decimals.
/// Costs are non-negative per firestore.rules; the sign branch is defensive.
String formatFuelCost(num value) {
  final parts = value.toDouble().toStringAsFixed(2).split('.');
  var intPart = parts[0];
  final negative = intPart.startsWith('-');
  if (negative) intPart = intPart.substring(1);
  final buffer = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write(',');
    buffer.write(intPart[i]);
  }
  return '${negative ? '-' : ''}₹$buffer.${parts[1]}';
}

/// Faint fuel-station line art for the history backdrop. All coordinates
/// are size fractions so it scales without overflow on any phone; every
/// stroke is low-opacity muted blue-grey with small amber accents, and
/// nothing animates (see [_FuelBackdrop]).
class _FuelBackdropPainter extends CustomPainter {
  const _FuelBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final steel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF8FA6C4).withValues(alpha: 0.22);
    final steelThin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF8FA6C4).withValues(alpha: 0.16);
    final amberSoft = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.amber.withValues(alpha: 0.45);
    final amberFill = Paint()..color = AppColors.amber.withValues(alpha: 0.6);

    // The hose/nozzle art moved into the summary card; the background
    // keeps the pump silhouette, gauge, arcs, rings, and droplets below.
    // Upper-left pump silhouette: rounded body, screen, and base.
    steelThin.strokeWidth = 3;
    final pump = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.03, h * 0.10, w * 0.15, h * 0.13),
      const Radius.circular(8),
    );
    canvas.drawRRect(pump, steelThin);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.055, h * 0.125, w * 0.10, h * 0.045),
      steelThin,
    );
    canvas.drawLine(
      Offset(w * 0.02, h * 0.235),
      Offset(w * 0.19, h * 0.235),
      steelThin,
    );

    // Right-middle gauge: muted arc, amber segment, ticks, needle, hub.
    final gaugeCenter = Offset(w * 0.88, h * 0.32);
    final gaugeR = w * 0.17;
    final gaugeRect = Rect.fromCircle(center: gaugeCenter, radius: gaugeR);
    steelThin.strokeWidth = 4;
    canvas.drawArc(gaugeRect, -math.pi * 0.9, math.pi * 1.15, false, steelThin);
    amberSoft.strokeWidth = 5;
    canvas.drawArc(gaugeRect, -math.pi * 0.9, math.pi * 0.35, false, amberSoft);
    steelThin.strokeWidth = 2;
    for (var i = 0; i <= 6; i++) {
      final angle = -math.pi * 0.9 + math.pi * 1.15 * (i / 6);
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        gaugeCenter + dir * gaugeR * 0.78,
        gaugeCenter + dir * gaugeR * 0.92,
        steelThin,
      );
    }
    final needleAngle = -math.pi * 0.35;
    final needleDir = Offset(math.cos(needleAngle), math.sin(needleAngle));
    steel.strokeWidth = 3;
    canvas.drawLine(
      gaugeCenter,
      gaugeCenter + needleDir * gaugeR * 0.66,
      steel,
    );
    canvas.drawCircle(gaugeCenter, 4, amberFill);

    // Bottom flowing arcs: concentric sweeps rising from below the screen.
    final arcCenter = Offset(w * 0.5, h * 1.18);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    arcPaint.color = AppColors.amber.withValues(alpha: 0.3);
    arcPaint.strokeWidth = 3;
    canvas.drawArc(
      Rect.fromCircle(center: arcCenter, radius: h * 0.30),
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      arcPaint,
    );
    arcPaint.color = const Color(0xFF8FA6C4).withValues(alpha: 0.18);
    arcPaint.strokeWidth = 2;
    canvas.drawArc(
      Rect.fromCircle(center: arcCenter, radius: h * 0.37),
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: arcCenter, radius: h * 0.44),
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      arcPaint,
    );

    // Faint rings + droplet outlines scattered in the lower half.
    steelThin.strokeWidth = 2;
    canvas.drawCircle(Offset(w * 0.12, h * 0.72), w * 0.055, steelThin);
    canvas.drawCircle(Offset(w * 0.90, h * 0.66), w * 0.04, steelThin);
    final dropPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF8FA6C4).withValues(alpha: 0.18);
    canvas.drawPath(_drop(Offset(w * 0.20, h * 0.86), 6), dropPaint);
    canvas.drawPath(_drop(Offset(w * 0.78, h * 0.90), 5), dropPaint);
  }

  /// Teardrop outline centered at [c] with nominal radius [r].
  Path _drop(Offset c, double r) {
    return Path()
      ..moveTo(c.dx, c.dy - r)
      ..cubicTo(
        c.dx + r * 0.8,
        c.dy - r * 0.1,
        c.dx + r * 0.55,
        c.dy + r * 0.7,
        c.dx,
        c.dy + r * 0.7,
      )
      ..cubicTo(
        c.dx - r * 0.55,
        c.dy + r * 0.7,
        c.dx - r * 0.8,
        c.dy - r * 0.1,
        c.dx,
        c.dy - r,
      )
      ..close();
  }

  @override
  bool shouldRepaint(_FuelBackdropPainter oldDelegate) => false;
}

/// Detailed golden nozzle for the summary card's upper-right corner:
/// curved hose with sheen, faceted body with grip + trigger, tapered
/// spout, and falling droplet — MainStnd golds with darker amber shading.
/// Sized by its parent and fully inside the card; static painting.
class _SummaryHosePainter extends CustomPainter {
  const _SummaryHosePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Hose sweeping in from the top edge toward the body.
    final hoseBase = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 14
      ..color = const Color(0xFFB07E0B);
    final hoseSheen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = const Color(0xFFFFE08A);
    final hosePath = Path()
      ..moveTo(size.width * 0.38, -6)
      ..quadraticBezierTo(
        size.width * 0.65,
        size.height * 0.04,
        size.width * 0.82,
        size.height * 0.26,
      );
    canvas.drawPath(hosePath, hoseBase);
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.36, -6)
        ..quadraticBezierTo(
          size.width * 0.63,
          size.height * 0.02,
          size.width * 0.80,
          size.height * 0.24,
        ),
      hoseSheen,
    );

    // Nozzle body group, angled like a pistol grip.
    canvas.save();
    canvas.translate(size.width * 0.73, size.height * 0.32);
    canvas.rotate(-0.55);
    const body = Color(0xFFD9A514);
    const bodyShade = Color(0xFF9A6F06);
    const bodyHi = Color(0xFFFFE08A);
    // Main housing.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-26, -13, 52, 26),
        const Radius.circular(7),
      ),
      Paint()..color = body,
    );
    // Top highlight + bottom shade for dimension.
    canvas.drawLine(
      const Offset(-20, -8),
      const Offset(18, -8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = bodyHi,
    );
    canvas.drawLine(
      const Offset(-20, 9),
      const Offset(20, 9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = bodyShade,
    );
    // Grip below the housing.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 10, 16, 30),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFFC08F0D),
    );
    // Trigger.
    canvas.drawLine(
      const Offset(4, 14),
      const Offset(10, 24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = const Color(0xFF7A5604),
    );
    // Spout socket on the housing's left face.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-36, -8, 10, 16),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFB07E0B),
    );
    canvas.restore();

    // Tapered spout from the socket down-left to the tip.
    final spout = Path()
      ..moveTo(size.width * 0.545, size.height * 0.26)
      ..lineTo(size.width * 0.59, size.height * 0.35)
      ..lineTo(size.width * 0.395, size.height * 0.63)
      ..lineTo(size.width * 0.35, size.height * 0.56)
      ..close();
    canvas.drawPath(spout, Paint()..color = body);
    // Dark tip cap.
    final tip = Path()
      ..moveTo(size.width * 0.395, size.height * 0.63)
      ..lineTo(size.width * 0.35, size.height * 0.56)
      ..lineTo(size.width * 0.315, size.height * 0.60)
      ..lineTo(size.width * 0.36, size.height * 0.67)
      ..close();
    canvas.drawPath(tip, Paint()..color = const Color(0xFF8A6107));

    // Falling droplet below the tip.
    final c = Offset(size.width * 0.32, size.height * 0.80);
    const r = 6.0;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..cubicTo(
          c.dx + r * 0.8,
          c.dy - r * 0.1,
          c.dx + r * 0.55,
          c.dy + r * 0.7,
          c.dx,
          c.dy + r * 0.7,
        )
        ..cubicTo(
          c.dx - r * 0.55,
          c.dy + r * 0.7,
          c.dx - r * 0.8,
          c.dy - r * 0.1,
          c.dx,
          c.dy - r,
        )
        ..close(),
      Paint()..color = AppColors.amber,
    );
  }

  @override
  bool shouldRepaint(_SummaryHosePainter oldDelegate) => false;
}
