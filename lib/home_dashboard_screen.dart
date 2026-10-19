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
//   * T-401 Rides tab (ridesTabBuilder), the Fuel tab (fuelTabBuilder)
//     and the T-315 purchase-date hook (onPurchaseDateSaved) are threaded
//     to every BikeDetailScreen push.
//   * the Fill-ups stat opens FillUpHistoryScreen for the displayed bike.
//   * the next-service card reads the sealed ServiceStatus API.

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
import 'features/maintenance/presentation/screens/maintenance_debug_screen.dart';
import 'features/reminders/presentation/screens/reminder_settings_screen.dart';

const _muted = Color(0xFF9AA3AB);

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
    this.fuelTabBuilder,
    this.onPurchaseDateSaved,
    this.onReminderSaved,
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

  /// Builds the Fuel tab content for [bikeId]. Wired by the composition
  /// root, for the same reason as [ridesTabBuilder]. Null keeps the
  /// historical placeholder.
  final Widget Function(String bikeId)? fuelTabBuilder;

  /// T-315 seam: fired after a purchase date is saved. Wired by the
  /// composition root through BikeDetailScreen.
  final Future<void> Function()? onPurchaseDateSaved;

  /// T-315 seam: re-evaluates reminder schedules after the reminder
  /// settings are saved from the dashboard header. Wired by the
  /// composition root (which owns the Riverpod ref). Null skips the
  /// reconcile and still opens the settings screen.
  final Future<void> Function()? onReminderSaved;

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
          fuelTabBuilder: widget.fuelTabBuilder,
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
                        // Transparent header over the shared background
                        // layer: no Container/decoration behind it, so the
                        // wheels and blue extend uninterrupted underneath.
                        _DashboardHeader(
                          uid: widget.uid,
                          signingOut: widget.signingOut,
                          onSignOut: widget.onSignOut,
                          onReminderSaved: widget.onReminderSaved,
                        ),
                        // Breathing room between the header and the first
                        // card: tighter on short screens so the dashboard
                        // still fits without scrolling.
                        SizedBox(height: h < 680 ? 8.0 : 12.0),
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
                            odometerKm: displayed!.currentOdometer,
                            compact: h < 680,
                          ),
                          SizedBox(height: gap),
                          _FuelDriven(
                            key: _fuelKey,
                            uid: widget.uid,
                            bike: displayed,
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

/// Transparent dashboard header: title left, debug / reminder-settings /
/// sign-out actions right. Deliberately decoration-free -- it renders over
/// the dashboard's single background layer (blue + wheels), so there is no
/// header strip or seam. Same contents and flows as the former AppBar.
class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.uid,
    required this.signingOut,
    required this.onSignOut,
    required this.onReminderSaved,
  });

  final String uid;
  final bool signingOut;
  final VoidCallback onSignOut;
  final Future<void> Function()? onReminderSaved;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text(
          'MainStnd',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
        ),
        const Spacer(),
        // Developer debug access.
        IconButton(
          icon: const Icon(Icons.bug_report),
          color: Colors.white,
          tooltip: 'Debug tools',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => MaintenanceDebugScreen(uid: uid)),
          ),
        ),
        // Reminder settings (T-315).
        IconButton(
          icon: const Icon(Icons.notifications_outlined),
          color: Colors.white,
          tooltip: 'Reminder settings',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  ReminderSettingsScreen(uid: uid, onSaved: onReminderSaved),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.logout),
          color: Colors.white,
          tooltip: signingOut ? 'Signing out...' : 'Sign out',
          onPressed: signingOut ? null : onSignOut,
        ),
      ],
    );
  }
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
    required this.odometerKm,
    required this.compact,
  });

  final String uid;
  final List<Bike> pages;
  final PageController controller;
  final int pageIndex;
  final String? defaultBikeId;
  final List<Bike> bikes;
  final Future<void> Function(String bikeId) updateDefaultBikeId;
  final ValueChanged<int> onPageChanged;

  /// Displayed-page odometer for the rolling drums below the carousel.
  final int odometerKm;

  /// Compact rhythm on shorter screens (smaller drums/gaps).
  final bool compact;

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
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: SizedBox(
        height: compact ? 158 : 172,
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
            SizedBox(height: compact ? 4 : 6),
            // Mechanical rolling drums for the displayed bike's odometer.
            _RollingDrums(value: odometerKm, compact: compact),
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

/// Premium mechanical odometer: fixed drums that roll vertically to a new
/// value only when [value] actually changes. Parent rebuilds with the same
/// value are a no-op, so the display stays stable.
class _RollingDrums extends StatefulWidget {
  const _RollingDrums({required this.value, required this.compact});

  /// Displayed odometer kilometres, from the bike record.
  final int value;
  final bool compact;

  @override
  State<_RollingDrums> createState() => _RollingDrumsState();
}

class _RollingDrumsState extends State<_RollingDrums> {
  late String _shown;
  late String _prevShown;

  @override
  void initState() {
    super.initState();
    _shown = _drums(widget.value);
    _prevShown = _shown;
  }

  @override
  void didUpdateWidget(covariant _RollingDrums oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      setState(() {
        _prevShown = _shown;
        _shown = _drums(widget.value);
      });
    }
  }

  /// Six fixed drums with leading zeros (stable width up to 999,999 km);
  /// longer values render all their digits.
  static String _drums(int value) {
    final raw = value.toString();
    return raw.length < 6 ? raw.padLeft(6, '0') : raw;
  }

  @override
  Widget build(BuildContext context) {
    var prev = _prevShown;
    final digits = _shown;
    // Length changes (e.g. 999,999 — 1,000,000): left-pad the old string
    // so every visible drum still rolls from a real previous digit.
    if (prev.length < digits.length) {
      prev = prev.padLeft(digits.length, '0');
    }
    final drumH = widget.compact ? 26.0 : 30.0;
    final cellW = widget.compact ? 26.0 : 30.0;
    return Center(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 8,
          vertical: widget.compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A414E), Color(0xFF14171D)],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.amber.withValues(alpha: 0.7),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: AppColors.amber.withValues(alpha: 0.18),
              blurRadius: 16,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < digits.length; i++)
              _DigitDrum(
                from: int.parse(prev[i]),
                to: int.parse(digits[i]),
                digitHeight: drumH,
                cellWidth: cellW,
              ),
            const SizedBox(width: 8),
            const Text(
              'km',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.amber,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One rolling drum: a clipped 0—9 strip translating vertically from
/// [from] to [to] (forward roll, wrapping 9—0). Identical digits stay put.
class _DigitDrum extends StatefulWidget {
  const _DigitDrum({
    required this.from,
    required this.to,
    required this.digitHeight,
    required this.cellWidth,
  });

  final int from;
  final int to;
  final double digitHeight;
  final double cellWidth;

  @override
  State<_DigitDrum> createState() => _DigitDrumState();
}

class _DigitDrumState extends State<_DigitDrum>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _from;
  late int _to;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _from = widget.from;
    _to = widget.to;
    if (_from == _to) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant _DigitDrum oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.from != _from || widget.to != _to) {
      _from = widget.from;
      _to = widget.to;
      if (_from == _to) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const digitStyle = TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      color: Colors.white,
      height: 1.0,
    );
    return Container(
      width: widget.cellWidth,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF20242E), Color(0xFF05070B)],
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) {
          // Forward roll distance, wrapping 9—0 through the doubled strip.
          final distance = (_to - _from) % 10;
          final offset = -(_from + _controller.value * distance);
          return ClipRect(
            child: SizedBox(
              height: widget.digitHeight,
              child: Stack(
                children: [
                  Positioned(
                    top: offset * widget.digitHeight,
                    left: 0,
                    right: 0,
                    child: Column(
                      children: [
                        for (var d = 0; d < 20; d++)
                          SizedBox(
                            height: widget.digitHeight,
                            child: Center(
                              child: Text('${d % 10}', style: digitStyle),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One carousel page: icon, ACTIVE badge, name, registration. No odometer
/// here by design — the rolling drums below own that display.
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

/// Fuel-derived summary row. Owns a cached readByBike future
/// so parent rebuilds (bike stream, reminder) do not refetch on every
/// frame. No new provider: reads FillUpRepository directly.
class _FuelDriven extends ConsumerStatefulWidget {
  const _FuelDriven({super.key, required this.uid, required this.bike});

  final String uid;
  final Bike bike;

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
                monthName: monthNames[DateTime.now().month - 1],
                monthLitres: 0,
                monthCost: null,
                mileageValue: '…',
                mileageUnit: '',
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
                monthName: monthNames[DateTime.now().month - 1],
                monthLitres: 0,
                monthCost: null,
                mileageValue: '--',
                mileageUnit: '',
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
        final summary = monthFuelSummary(fillUps);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ClusterRow(
              monthName: monthNames[DateTime.now().month - 1],
              monthLitres: summary.litres,
              monthCost: summary.cost,
              mileageValue: mileage != null ? mileage.toStringAsFixed(1) : '--',
              mileageUnit: mileage != null ? 'km/l' : '',
              onSummaryTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FillUpHistoryScreen(
                    uid: widget.uid,
                    bikeId: widget.bike.bikeId,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Fuel Summary row: the shared card with the dashboard mileage metric
/// included. Tapping opens the bike's Fill-up History, preserving the
/// previous fuel count-card navigation contract.
class _ClusterRow extends StatelessWidget {
  const _ClusterRow({
    required this.monthName,
    required this.monthLitres,
    required this.monthCost,
    required this.mileageValue,
    required this.mileageUnit,
    this.onSummaryTap,
  });

  final String monthName;
  final double monthLitres;
  final double? monthCost;
  final String mileageValue;
  final String mileageUnit;

  /// Opens Fill-up History for the cluster's bike. Null keeps the
  /// cluster static.
  final VoidCallback? onSummaryTap;

  @override
  Widget build(BuildContext context) {
    return MonthSummaryCard(
      monthName: monthName,
      litres: monthLitres,
      cost: monthCost,
      compact: true,
              mileageValue: mileageValue == '--' || mileageValue == '…'
          ? null
          : mileageValue,
      mileageUnit: mileageUnit.isEmpty ? null : mileageUnit,
      onTap: onSummaryTap,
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
///
/// Positioning accounts for the system safe areas: the overlay itself spans
/// the full screen (so the scrim + blur stay full-bleed), but the close
/// button and action rows are offset by the system insets. The dashboard's
/// closed + button lives inside a SafeArea at right 16 / bottom 8, so the
/// overlay close button uses the same right/bottom plus the live insets --
/// the visible yellow button never moves when the menu opens or closes.
class _ActionOverlay extends StatefulWidget {
  const _ActionOverlay({
    required this.onClose,
    required this.onFillUp,
    required this.onAddBike,
  });

  final VoidCallback onClose;
  final VoidCallback onFillUp;
  final VoidCallback onAddBike;

  @override
  State<_ActionOverlay> createState() => _ActionOverlayState();
}

class _ActionOverlayState extends State<_ActionOverlay> {
  /// Settles one frame after insert so the close icon rotates in from the
  /// + orientation instead of popping. Purely presentational: the wheel
  /// controllers and overlay show/hide flow are untouched.
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _settled = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    // System insets at the overlay level (the overlay sits above the
    // dashboard's SafeArea, so it must re-apply them for the controls).
    final insets = MediaQuery.paddingOf(context);
    final sideOffset = 16 + insets.right;
    // Closed + button: bottom 8 inside SafeArea -> 8 + bottom inset from
    // the physical edge. Same anchor here keeps it pixel-stable.
    final fabBottom = 8 + insets.bottom;
    // Action rows keep their 24px gap above the 56px button.
    final actionsBottom = fabBottom + 56 + 24;
    return Stack(
      children: [
        // Scrim: closes on outside tap.
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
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
          right: sideOffset,
          bottom: actionsBottom,
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _OverlayActionRow(
                  label: 'Fill-up',
                  icon: Icons.local_gas_station,
                  onTap: widget.onFillUp,
                ),
                const SizedBox(height: 10),
                _OverlayActionRow(
                  label: 'Add Bike',
                  icon: Icons.two_wheeler,
                  onTap: widget.onAddBike,
                ),
              ],
            ),
          ),
        ),
        // Sharp close button over the FAB slot.
        Positioned(
          right: sideOffset,
          bottom: fabBottom,
          child: GestureDetector(
            onTap: widget.onClose,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.amber,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: AnimatedRotation(
                turns: _settled ? 0 : 0.125,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.close, color: AppColors.ink, size: 30),
              ),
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
