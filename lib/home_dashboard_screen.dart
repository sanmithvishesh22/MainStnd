// Home/Dashboard content for the signed-in home: a premium motorcycle
// control center on one screen (no scrolling).
//
// Composition-level widget (like main.dart): the one place allowed to read
// both maintenance and fuel providers together. Takes the uid, the bike
// list, and the default-bike facts as arguments -- the same T-111 pattern
// BikeListScreen already uses -- and reuses every existing data path:
//   * active bike via effectiveActiveBikeId (bike_repository.dart)
//   * vehicle name via vehicleDisplayNameProvider
//   * fill-ups via FillUpRepository.readByBike (no new provider)
//   * mileage via MileageCalculator.averageKmPerLitre (cumulative average
//     across valid intervals; pure, no new provider)
//   * next service via nextServiceReminderProvider
// Navigation reuses the existing Navigator.push/MaterialPageRoute pattern
// (BikeDetail, AddBike, FillUpEntry, history screens).
// No go_router, no new providers/repos, no fake statistics.
//
// Functional contracts preserved through the visual reskin:
//   * bike selection stays in showBikeSelector (tap "View all bikes");
//     sold bikes stay unselectable via availableBikes; browsing the
//     carousel never writes defaultBikeId.
//   * T-401 Rides tab (ridesTabBuilder) and T-315 purchase-date hook
//     (onPurchaseDateSaved) are threaded to every BikeDetailScreen push.
//   * the Fill-ups stat opens FillUpHistoryScreen for the displayed bike.
//   * the next-service card reads the sealed ServiceStatus API.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/bikes/bike_repository.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/widgets/auth_chrome.dart';
import 'features/fuel/domain/mileage_calculator.dart';
import 'features/fuel/domain/models/fill_up.dart';
import 'features/fuel/presentation/providers/fuel_providers.dart';
import 'features/fuel/presentation/screens/fill_up_entry_screen.dart';
import 'features/fuel/presentation/screens/fill_up_history_screen.dart';
import 'features/maintenance/domain/reminder_calculator.dart';
import 'features/maintenance/presentation/providers/maintenance_providers.dart';
import 'features/maintenance/presentation/screens/add_bike_screen.dart';
import 'features/maintenance/presentation/screens/bike_detail_screen.dart';

const _muted = Color(0xFF9AA3AB);

/// Thousands separators for odometer display ("5000" -> "5,000").
String _commas(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String _formatDate(DateTime timestamp) {
  final local = timestamp.toLocal();
  return '${local.day}/${local.month}/${local.year}';
}

/// "12.0" -> "12", "12.34" -> "12.34".
String _trimNum(num value) {
  final text = value.toString();
  if (!text.contains('.')) return text;
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({
    super.key,
    required this.uid,
    required this.bikes,
    required this.defaultBikeId,
    required this.updateDefaultBikeId,
    required this.signingOut,
    required this.signOutRefusal,
    required this.onSignOut,
    this.ridesTabBuilder,
    this.onPurchaseDateSaved,
  });

  final String uid;
  final List<Bike> bikes;
  final String? defaultBikeId;
  final Future<void> Function(String bikeId) updateDefaultBikeId;
  final bool signingOut;
  final String? signOutRefusal;
  final VoidCallback onSignOut;

  /// T-401 seam: builds the Rides tab content for [bikeId]. Wired by the
  /// composition root (the only place allowed to construct across
  /// features). Null keeps the historical placeholder.
  final Widget Function(String bikeId)? ridesTabBuilder;

  /// T-315 seam: fired after a purchase date is saved. Wired by the
  /// composition root through BikeDetailScreen.
  final Future<void> Function()? onPurchaseDateSaved;

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen>
    with SingleTickerProviderStateMixin {
  /// Same slow background rotation as the auth screens (shared widget, own
  /// controller; only the wheel subtrees rebuild on tick).
  late final AnimationController _wheels;

  /// Vertical bike carousel state. Browsing never writes defaultBikeId:
  /// the ACTIVE badge always reflects the existing default-bike state.
  late final PageController _pages;
  int _page = 0;

  /// Refresh handle for the fuel sections below: after a fill-up save
  /// returns true, the cached readByBike future is recreated in place —
  /// no remount, no new providers, no stream changes.
  final GlobalKey<_FuelDrivenState> _fuelKey = GlobalKey<_FuelDrivenState>();

  void _reloadFuel() => _fuelKey.currentState?._reload();

  @override
  void initState() {
    super.initState();
    _wheels = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    // The displayed section must start on the active bike, not always the
    // first row: the controller and the page state share one initial page.
    _page = _initialPage();
    _pages = PageController(initialPage: _page);
  }

  int _initialPage() {
    final available = availableBikes(widget.bikes);
    final activeBikeId = effectiveActiveBikeId(
      bikes: widget.bikes,
      defaultBikeId: widget.defaultBikeId,
    );
    final index = available.indexWhere((b) => b.bikeId == activeBikeId);
    return index < 0 ? 0 : index;
  }

  @override
  void didUpdateWidget(covariant HomeDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // New/removed bikes (e.g. after Add Bike returns): keep the page in
    // range without moving the rider away from what they were viewing.
    final available = availableBikes(widget.bikes);
    if (available.isEmpty) {
      _page = 0;
    } else if (_page >= available.length) {
      _page = available.length - 1;
      _pages.jumpToPage(_page);
    }
  }

  @override
  void dispose() {
    _wheels.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _openDetail(Bike bike, String bikeName) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BikeDetailScreen(
          uid: widget.uid,
          bikeId: bike.bikeId,
          bikeName: bikeName,
          onPurchaseDateSaved: widget.onPurchaseDateSaved,
          ridesTabBuilder: widget.ridesTabBuilder,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = availableBikes(widget.bikes);
    final activeBikeId = effectiveActiveBikeId(
      bikes: widget.bikes,
      defaultBikeId: widget.defaultBikeId,
    );
    Bike? activeBike;
    for (final b in widget.bikes) {
      if (b.bikeId == activeBikeId) {
        activeBike = b;
        break;
      }
    }
    // Displayed page: browsing the carousel never changes the active
    // bike; every section below reads live data for the displayed bike.
    final displayed = available.isEmpty
        ? null
        : available[_page.clamp(0, available.length - 1)];
    final bike = activeBike;

    return LayoutBuilder(
      builder: (context, viewport) {
        final h = viewport.maxHeight;
        // Fixed compact rhythm; gaps shrink on short screens instead of
        // scrolling. Minimum total stays under ~600px.
        final gap = h < 680 ? 6.0 : 10.0;
        final dial = (h * 0.205).clamp(126.0, 164.0);
        final wheelSize = (MediaQuery.sizeOf(context).shortestSide * 0.95)
            .clamp(260.0, 420.0);
        return Stack(
          children: [
            // Same rotating wheels as the auth screens, behind the content.
            Positioned(
              top: -wheelSize * 0.58,
              right: -wheelSize * 0.58,
              child: SpinningWheel(animation: _wheels, size: wheelSize),
            ),
            Positioned(
              bottom: -wheelSize * 0.6,
              left: -wheelSize * 0.6,
              child: SpinningWheel(animation: _wheels, size: wheelSize * 1.1),
            ),
            SafeArea(
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.signOutRefusal != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              widget.signOutRefusal!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        if (bike == null)
                          _NoActiveBikeCard(
                            uid: widget.uid,
                            updateDefaultBikeId: widget.updateDefaultBikeId,
                          )
                        else ...[
                          _BikeCarousel(
                            uid: widget.uid,
                            pages: available,
                            controller: _pages,
                            pageIndex: _page.clamp(0, available.length - 1),
                            defaultBikeId: widget.defaultBikeId,
                            bikes: widget.bikes,
                            updateDefaultBikeId: widget.updateDefaultBikeId,
                            onPageChanged: (index) =>
                                setState(() => _page = index),
                            onBikeTap: _openDetail,
                          ),
                          SizedBox(height: gap),
                          _FuelDriven(
                            key: _fuelKey,
                            uid: widget.uid,
                            bike: displayed!,
                            bikes: widget.bikes,
                            defaultBikeId: widget.defaultBikeId,
                            dialSize: dial,
                            onFillUpSaved: _reloadFuel,
                          ),
                          SizedBox(height: gap * 0.8),
                          _ServiceCard(
                            uid: widget.uid,
                            bikeId: displayed.bikeId,
                          ),
                        ],
                        const Spacer(),
                      ],
                    ),
                  ),
                  if (displayed != null)
                    Positioned(
                      right: 16,
                      bottom: 8,
                      child: _ActionMenu(
                        uid: widget.uid,
                        bikes: widget.bikes,
                        defaultBikeId: widget.defaultBikeId,
                        bike: displayed,
                        updateDefaultBikeId: widget.updateDefaultBikeId,
                        onFillUpSaved: _reloadFuel,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// My Bikes selector sheet, opened from "View all bikes". Lists ONLY
/// eligible (non-sold) bikes: a row means "make this my current/default
/// bike" (persisted through the existing default-bike mechanism), never a
/// Bike Details push. Sold bikes stay unselectable via availableBikes.
Future<void> showBikeSelector(
  BuildContext context, {
  required List<Bike> bikes,
  required String? defaultBikeId,
  required Future<void> Function(String bikeId) updateDefaultBikeId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'My Bikes',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          Flexible(
            child: Builder(
              builder: (context) {
                // Selection rule: sold bikes are never selectable. The
                // shared availableBikes filter is the single enforcement
                // point — no per-widget status checks.
                final eligible = availableBikes(bikes);
                if (eligible.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No active bikes available.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView(
                  shrinkWrap: true,
                  children: [
                    for (final bike in eligible)
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 8,
                          right: 8,
                          bottom: 8,
                        ),
                        child: _DashboardBikeTile(
                          bike: bike,
                          isDefault: bike.bikeId == defaultBikeId,
                          updateDefaultBikeId: updateDefaultBikeId,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

/// Truthful compact state when no active bike exists (all sold/resolving).
class _NoActiveBikeCard extends StatelessWidget {
  const _NoActiveBikeCard({
    required this.uid,
    required this.updateDefaultBikeId,
  });

  final String uid;
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'No active bike',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pick an active bike or add a new one to see stats.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _muted),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AddBikeScreen(
                  uid: uid,
                  updateDefaultBikeId: updateDefaultBikeId,
                  // Navigation home is owned by AddBikeScreen itself.
                ),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.amber,
              foregroundColor: AppColors.ink,
            ),
            child: const Text('Add Bike'),
          ),
        ],
      ),
    );
  }
}

/// Shared dark surface for dashboard cards: subtle top-light gradient,
/// restrained hairline edge, and soft depth shadow.
///
/// [edge] scales the border highlight (hero uses a stronger edge, small
/// stat cards a softer one). Depth comes from the shadow, never neon.
class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.padding, this.edge});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// 1.0 is the standard edge; higher strengthens the highlight.
  final double? edge;

  @override
  Widget build(BuildContext context) {
    final strength = (edge ?? 1.0).clamp(0.5, 1.6);
    return Container(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF343A47), AppColors.coal],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.11 * strength),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28 + 0.06 * strength),
            blurRadius: 18 + 6 * strength,
            offset: Offset(0, 6 + 3 * strength),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Vertical bike browser. Tapping a page opens its Bike Details (with the
/// composition-root seams); "View all bikes" opens the My Bikes selector.
/// Browsing pages never writes defaultBikeId.
class _BikeCarousel extends StatelessWidget {
  const _BikeCarousel({
    required this.uid,
    required this.pages,
    required this.controller,
    required this.pageIndex,
    required this.defaultBikeId,
    required this.bikes,
    required this.updateDefaultBikeId,
    required this.onPageChanged,
    required this.onBikeTap,
  });

  final String uid;
  final List<Bike> pages;
  final PageController controller;
  final int pageIndex;
  final String? defaultBikeId;
  final List<Bike> bikes;
  final Future<void> Function(String bikeId) updateDefaultBikeId;
  final ValueChanged<int> onPageChanged;

  /// Opens Bike Details for the tapped carousel page.
  final void Function(Bike bike, String bikeName) onBikeTap;

  void _openSelector(BuildContext context) {
    showBikeSelector(
      context,
      bikes: bikes,
      defaultBikeId: defaultBikeId,
      updateDefaultBikeId: updateDefaultBikeId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _Surface(
      edge: 1.4,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: SizedBox(
        height: 112,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  PageView.builder(
                    scrollDirection: Axis.vertical,
                    controller: controller,
                    itemCount: pages.length,
                    onPageChanged: onPageChanged,
                    itemBuilder: (context, index) => _BikePage(
                      bike: pages[index],
                      isDefault: pages[index].bikeId == defaultBikeId,
                      onTap: () => onBikeTap(
                        pages[index],
                        pages[index].registrationNumber ??
                            pages[index].vehicleId,
                      ),
                    ),
                  ),
                  // Separator + dot indicator: one dot per real bike,
                  // kept clear of the content by the reserved width.
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 1,
                            height: 44,
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < pages.length; i++)
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  width: i == pageIndex ? 7 : 5,
                                  height: i == pageIndex ? 7 : 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i == pageIndex
                                        ? AppColors.amber
                                        : Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => _openSelector(context),
                child: const Text(
                  'View all bikes',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.amber,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One carousel page: icon, ACTIVE badge, name, registration. No odometer
/// here by design — the dial below owns that display.
class _BikePage extends ConsumerWidget {
  const _BikePage({
    required this.bike,
    required this.isDefault,
    required this.onTap,
  });

  final Bike bike;
  final bool isDefault;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameAsync = ref.watch(vehicleDisplayNameProvider(bike.vehicleId));
    final name = nameAsync.when(
      data: (value) => value ?? bike.vehicleId,
      loading: () => '...',
      error: (_, _) => bike.vehicleId,
    );
    final registration = bike.registrationNumber;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppColors.amber,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.two_wheeler,
              color: AppColors.ink,
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                if (isDefault)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 3),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.green.withValues(alpha: 0.5),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, color: Colors.green, size: 8),
                            SizedBox(width: 4),
                            Text(
                              'ACTIVE BIKE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                if (registration != null && registration.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        registration,
                        maxLines: 1,
                        style: const TextStyle(fontSize: 13, color: _muted),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.amber, size: 22),
          // Reserved width for the separator + dot indicator overlay, so
          // the arrow stays near the bike name.
          const SizedBox(width: 54),
        ],
      ),
    );
  }
}

/// Fuel-derived cluster + recent fill-up. Owns a cached readByBike future
/// so parent rebuilds (bike stream, reminder) do not refetch on every
/// frame. No new provider: reads FillUpRepository directly.
class _FuelDriven extends ConsumerStatefulWidget {
  const _FuelDriven({
    super.key,
    required this.uid,
    required this.bike,
    required this.bikes,
    required this.defaultBikeId,
    required this.dialSize,
    required this.onFillUpSaved,
  });

  final String uid;
  final Bike bike;

  /// Threaded to the fill-up entry selector (read-only here).
  final List<Bike> bikes;
  final String? defaultBikeId;

  final double dialSize;

  /// Called when a fill-up save returns true, to recreate the cached
  /// readByBike future in place.
  final VoidCallback onFillUpSaved;

  @override
  ConsumerState<_FuelDriven> createState() => _FuelDrivenState();
}

class _FuelDrivenState extends ConsumerState<_FuelDriven> {
  Future<List<FillUp>>? _future;
  String? _loadedBikeId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _FuelDriven oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bike.bikeId != widget.bike.bikeId) _load();
  }

  void _load() {
    _loadedBikeId = widget.bike.bikeId;
    _future = ref.read(fillUpRepositoryProvider).readByBike(_loadedBikeId!);
  }

  void _reload() => setState(_load);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<FillUp>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ClusterRow(
                dialSize: widget.dialSize,
                mileageText: '…',
                fuelText: '…',
                odometerKm: widget.bike.currentOdometer,
                animateDial: false,
              ),
              const SizedBox(height: 8),
              const _Surface(
                child: Row(
                  children: [
                    SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Loading fuel data…',
                      style: TextStyle(color: _muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        if (snapshot.hasError) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ClusterRow(
                dialSize: widget.dialSize,
                mileageText: '--',
                fuelText: '--',
                odometerKm: widget.bike.currentOdometer,
                animateDial: false,
              ),
              const SizedBox(height: 8),
              _Surface(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Could not load fuel data.\n${snapshot.error}',
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                    TextButton(onPressed: _reload, child: const Text('Retry')),
                  ],
                ),
              ),
            ],
          );
        }
        final fillUps = snapshot.data ?? const <FillUp>[];
        const calc = MileageCalculator();
        final mileage = calc.averageKmPerLitre(fillUps);
        final totalLitres = fillUps.fold<double>(0, (sum, f) => sum + f.litres);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ClusterRow(
              dialSize: widget.dialSize,
              mileageText: mileage != null
                  ? '${mileage.toStringAsFixed(1)} km/L'
                  : '--',
              fuelText: fillUps.isEmpty ? '--' : '${_trimNum(totalLitres)} L',
              odometerKm: widget.bike.currentOdometer,
              animateDial: true,
              onFuelTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FillUpHistoryScreen(
                    uid: widget.uid,
                    bikeId: widget.bike.bikeId,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _RecentFillUp(
              uid: widget.uid,
              bikeId: widget.bike.bikeId,
              bikes: widget.bikes,
              defaultBikeId: widget.defaultBikeId,
              fillUps: fillUps,
              onFillUpSaved: widget.onFillUpSaved,
            ),
          ],
        );
      },
    );
  }
}

/// Odometer dial flanked by the two stat boxes. The fuel box opens the
/// bike's Fill-up History; the tap target preserves the previous
/// count-card navigation contract.
class _ClusterRow extends StatelessWidget {
  const _ClusterRow({
    required this.dialSize,
    required this.mileageText,
    required this.fuelText,
    required this.odometerKm,
    required this.animateDial,
    this.onFuelTap,
  });

  final double dialSize;
  final String mileageText;
  final String fuelText;
  final int odometerKm;
  final bool animateDial;

  /// Opens Fill-up History for the cluster's bike. Null keeps the
  /// cluster static.
  final VoidCallback? onFuelTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: dialSize,
      child: Row(
        children: [
          Expanded(
            child: _StatBox(
              icon: Icons.speed,
              label: 'AVERAGE\nMILEAGE',
              value: mileageText,
            ),
          ),
          const SizedBox(width: 8),
          _OdometerDial(
            odometerKm: odometerKm,
            size: dialSize,
            animate: animateDial,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _FuelBox(
              icon: Icons.local_gas_station,
              label: 'FUEL\nLOGGED',
              value: fuelText,
              onTap: onFuelTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      edge: 0.8,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.amber, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: _muted, height: 1.2),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tappable fuel stat: preserves the Fill-ups count-card contract (tap
/// opens the bike's Fill-up History) inside the new cluster visuals.
class _FuelBox extends StatelessWidget {
  const _FuelBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: AppColors.amber, size: 22),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: _muted, height: 1.2),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ],
    );
    return _Surface(
      edge: 0.8,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: content,
            ),
    );
  }
}

/// Premium instrument-cluster dial. The yellow arc is decorative (it sweeps
/// with the count-up presentation animation); the number is the real
/// odometer from the bike provider.
class _OdometerDial extends StatefulWidget {
  const _OdometerDial({
    required this.odometerKm,
    required this.size,
    required this.animate,
  });

  final int odometerKm;
  final double size;
  final bool animate;

  @override
  State<_OdometerDial> createState() => _OdometerDialState();
}

class _OdometerDialState extends State<_OdometerDial>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<int> _count;
  late Animation<double> _sweep;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _retarget(animate: widget.animate);
  }

  @override
  void didUpdateWidget(covariant _OdometerDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.odometerKm != widget.odometerKm ||
        oldWidget.animate != widget.animate) {
      _retarget(animate: widget.animate);
    }
  }

  void _retarget({required bool animate}) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _count = IntTween(begin: 0, end: widget.odometerKm).animate(curved);
    _sweep = Tween<double>(begin: 0, end: 1).animate(curved);
    if (animate) {
      _controller.forward(from: 0);
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (_, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _DialPainter(_sweep.value),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ODOMETER',
                style: TextStyle(fontSize: 9, color: _muted),
              ),
              AnimatedBuilder(
                animation: _controller,
                builder: (_, _) => Text(
                  _commas(_count.value),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const Text('km', style: TextStyle(fontSize: 11, color: _muted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    const start = 0.75 * 3.14159265;
    const sweep = 1.5 * 3.14159265;

    canvas.drawCircle(center, radius * 0.99, Paint()..color = AppColors.coal);
    // Subtle premium outer rim around the instrument.
    canvas.drawCircle(
      center,
      radius * 0.985,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.14),
    );
    // Ticks across the 270-degree gauge sweep.
    for (var i = 0; i <= 26; i++) {
      final angle = start + sweep * (i / 26);
      final major = i % 9 == 0;
      final inner = radius * (major ? 0.8 : 0.85);
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * inner,
        center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.93,
        Paint()
          ..color = major ? const Color(0xFF9AA3AB) : AppColors.graphite
          ..strokeWidth = major ? 2.5 : 1.5,
      );
    }
    // Track + decorative yellow sweep.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = AppColors.graphite;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.66),
      start,
      sweep,
      false,
      track,
    );
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = AppColors.amber;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.66),
      start,
      sweep * progress.clamp(0.0, 1.0),
      false,
      arc,
    );
    // Dark inner face for the digits.
    canvas.drawCircle(center, radius * 0.5, Paint()..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(_DialPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _RecentFillUp extends StatelessWidget {
  const _RecentFillUp({
    required this.uid,
    required this.bikeId,
    required this.bikes,
    required this.defaultBikeId,
    required this.fillUps,
    required this.onFillUpSaved,
  });

  final String uid;
  final String bikeId;

  /// Threaded to the fill-up entry selector (read-only here).
  final List<Bike> bikes;
  final String? defaultBikeId;

  final List<FillUp> fillUps;

  /// Refreshes the fuel sections when a save returns true.
  final VoidCallback onFillUpSaved;

  void _openEntry(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FillUpEntryScreen(
          uid: uid,
          bikeId: bikeId,
          bikes: bikes,
          defaultBikeId: defaultBikeId,
        ),
      ),
    );
    if (saved == true) onFillUpSaved();
  }

  @override
  Widget build(BuildContext context) {
    final latest = fillUps.isEmpty ? null : fillUps.last;
    if (latest == null) {
      // Compact empty state: text column keeps full width, the action
      // sits in a width-capped slot so it can never squeeze the text
      // on narrow screens.
      return _Surface(
        child: Row(
          children: [
            const _RecentIcon(),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Recent Fill-up',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'No fill-ups yet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: Colors.white),
                  ),
                  Text(
                    'Log your first fill-up to start tracking fuel and mileage.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 128),
              child: ElevatedButton.icon(
                onPressed: () => _openEntry(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.amber,
                  foregroundColor: AppColors.ink,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text(
                  'Log Fill-up',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return _Surface(
      child: Row(
        children: [
          const _RecentIcon(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Recent Fill-up',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_formatDate(latest.timestamp)} • '
                  '${latest.litres.toStringAsFixed(1)} L @ '
                  '${_commas(latest.odometerKm)} km',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                ),
                Text(
                  '${latest.isFullTank ? 'Full tank' : 'Partial'}'
                  '${latest.costInr != null ? ' • ₹${_trimNum(latest.costInr!)}' : ''}'
                  ' • ${latest.authoritativeUpdatedAt != null ? 'Synced' : 'Pending sync'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right, color: _muted),
        ],
      ),
    );
  }
}

class _RecentIcon extends StatelessWidget {
  const _RecentIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.graphite.withValues(alpha: 0.5),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.local_gas_station,
        color: AppColors.amber,
        size: 22,
      ),
    );
  }
}

class _ServiceCard extends ConsumerWidget {
  const _ServiceCard({required this.uid, required this.bikeId});

  final String uid;
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminderAsync = ref.watch(
      nextServiceReminderProvider((uid: uid, bikeId: bikeId)),
    );

    return _Surface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.graphite.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.build, color: AppColors.amber, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: reminderAsync.when(
              loading: () => const Row(
                children: [
                  SizedBox(
                    height: 14,
                    width: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Checking service…',
                    style: TextStyle(fontSize: 13, color: _muted),
                  ),
                ],
              ),
              error: (err, _) => const Text(
                'Could not load service data.',
                style: TextStyle(color: Colors.red, fontSize: 13),
              ),
              data: (status) {
                // Local Phase-4 API: the provider returns a sealed
                // ServiceStatus; the reminder lives inside ServiceKnown and
                // is null when unevaluable or anchorless.
                final reminder = status is ServiceKnown
                    ? status.reminder
                    : null;
                if (reminder == null) {
                  return const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Next Service',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'No upcoming service found.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Next Service',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${reminder.scheduleEntry.serviceLabel} • ${reminder.urgency.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    if (reminder.kmRemaining != null ||
                        reminder.daysRemaining != null)
                      Text(
                        [
                          if (reminder.kmRemaining != null)
                            '${reminder.kmRemaining} km left',
                          if (reminder.daysRemaining != null)
                            '${reminder.daysRemaining} days left',
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen dashboard action overlay.
///
/// Closed it is only the yellow + button (same position/styling as
/// before). Tapping it opens a blurred, dimmed full-screen overlay with
/// two sharp action rows (Fill-up, Add Bike); the + becomes x.
/// Tapping x, the scrim, or an action closes the overlay. Actions reuse
/// the existing AddBikeScreen / FillUpEntryScreen navigation flows —
/// no new screens, no new navigation.
///
/// Bike Details stays reachable by tapping the carousel bike page, which
/// forwards both Phase-4 seams.
class _ActionMenu extends StatefulWidget {
  const _ActionMenu({
    required this.uid,
    required this.bikes,
    required this.defaultBikeId,
    required this.bike,
    required this.updateDefaultBikeId,
    required this.onFillUpSaved,
  });

  final String uid;
  final List<Bike> bikes;
  final String? defaultBikeId;
  final Bike bike;
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  /// Refreshes the fuel sections when a fill-up save returns true.
  final VoidCallback onFillUpSaved;

  @override
  State<_ActionMenu> createState() => _ActionMenuState();
}

class _ActionMenuState extends State<_ActionMenu> {
  OverlayEntry? _overlay;
  bool get _open => _overlay != null;

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _toggle() {
    if (_open) {
      _removeOverlay();
    } else {
      _insertOverlay();
    }
    setState(() {});
  }

  void _insertOverlay() {
    final overlay = Overlay.of(context);
    final entry = OverlayEntry(
      builder: (overlayContext) => _ActionOverlay(
        onClose: _toggle,
        onFillUp: _goFillUp,
        onAddBike: _goAddBike,
      ),
    );
    _overlay = entry;
    overlay.insert(entry);
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _goFillUp() async {
    _removeOverlay();
    setState(() {});
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FillUpEntryScreen(
          uid: widget.uid,
          bikeId: widget.bike.bikeId,
          bikes: widget.bikes,
          defaultBikeId: widget.defaultBikeId,
        ),
      ),
    );
    if (!mounted) return;
    if (saved == true) widget.onFillUpSaved();
  }

  void _goAddBike() {
    _removeOverlay();
    setState(() {});
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddBikeScreen(
          uid: widget.uid,
          updateDefaultBikeId: widget.updateDefaultBikeId,
          // Navigation home is owned by AddBikeScreen
          // itself (fixed implementation): no caller
          // context pop here.
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // While the overlay is open its own sharp × covers this slot; keep a
    // same-size placeholder so layout never shifts and semantics stay
    // singular (one close action, inside the overlay).
    if (_open) return const SizedBox(width: 56, height: 56);
    return GestureDetector(
      onTap: _toggle,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.amber,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: AppColors.amber.withValues(alpha: 0.4),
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

/// Full-screen overlay content: blurred + dimmed dashboard behind, sharp
/// action rows and close button above. Tapping the scrim closes.
class _ActionOverlay extends StatelessWidget {
  const _ActionOverlay({
    required this.onClose,
    required this.onFillUp,
    required this.onAddBike,
  });

  final VoidCallback onClose;
  final VoidCallback onFillUp;
  final VoidCallback onAddBike;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Scrim: closes on outside tap.
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: Container(color: Colors.black.withValues(alpha: 0.45)),
          ),
        ),
        // Blur over the dashboard only (this layer sits below the
        // controls, which stay sharp).
        Positioned.fill(
          child: IgnorePointer(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        // Sharp action rows, bottom-right above the FAB slot. IntrinsicWidth
        // keeps both cards exactly equal while shrink-fitting their
        // content instead of stretching to a fixed width.
        Positioned(
          right: 16,
          bottom: 88,
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _OverlayActionRow(
                  label: 'Fill-up',
                  icon: Icons.local_gas_station,
                  onTap: onFillUp,
                ),
                const SizedBox(height: 10),
                _OverlayActionRow(
                  label: 'Add Bike',
                  icon: Icons.two_wheeler,
                  onTap: onAddBike,
                ),
              ],
            ),
          ),
        ),
        // Sharp close button over the FAB slot.
        Positioned(
          right: 16,
          bottom: 8,
          child: GestureDetector(
            onTap: onClose,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.amber,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: const Icon(Icons.close, color: AppColors.ink, size: 30),
            ),
          ),
        ),
      ],
    );
  }
}

/// One overlay action row: label left, icon right, dark rounded surface.
class _OverlayActionRow extends StatelessWidget {
  const _OverlayActionRow({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.coal.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.36),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 4),
            const Spacer(),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.amber,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(width: 16),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.amber,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.ink, size: 24),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector tile reused by the My Bikes sheet: tapping selects the bike
/// as current/default through the existing persistence, then dismisses
/// the sheet. Sold bikes never reach this tile (availableBikes filter
/// at the call site).
class _DashboardBikeTile extends ConsumerWidget {
  const _DashboardBikeTile({
    required this.bike,
    required this.isDefault,
    required this.updateDefaultBikeId,
  });

  final Bike bike;
  final bool isDefault;

  /// Tapping a row means "make this my current/default bike", persisted
  /// through the existing default-bike mechanism, then back to the
  /// dashboard. It never opens Bike Details.
  final Future<void> Function(String bikeId) updateDefaultBikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameAsync = ref.watch(vehicleDisplayNameProvider(bike.vehicleId));
    final canonical = nameAsync.when(
      data: (name) => name ?? bike.vehicleId,
      loading: () => '...',
      error: (_, _) => bike.vehicleId,
    );
    final registration = bike.registrationNumber ?? '';
    final displayText = registration.isNotEmpty
        ? '$canonical - $registration'
        : canonical;

    return Card(
      child: ListTile(
        title: Text(displayText),
        subtitle: bike.status == BikeStatus.sold
            ? const Text('Sold')
            : isDefault
            ? const Text('Default')
            : null,
        trailing: isDefault
            ? const Icon(Icons.check)
            : const Icon(Icons.chevron_right),
        onTap: () async {
          await updateDefaultBikeId(bike.bikeId);
          if (context.mounted) {
            Navigator.of(context).pop();
          }
        },
      ),
    );
  }
}
