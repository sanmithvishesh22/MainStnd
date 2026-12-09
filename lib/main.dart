import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' show PluginUtilities;
import 'firebase_options.dart';
import 'core/database/app_database.dart';
import 'core/firebase/firestore_config.dart';
import 'core/sync/reference_data_hydrator.dart';
import 'core/sync/firestore_rate_limiter.dart';
import 'core/sync/sync_drain_coordinator.dart';
import 'core/sync/sync_queue_processor.dart';
import 'features/auth/domain/sign_out_guard.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/username_screen.dart';
import 'features/auth/presentation/screens/verify_email_screen.dart';
import 'features/fuel/presentation/providers/fuel_providers.dart';
import 'features/fuel/presentation/screens/fuel_tab.dart';
import 'features/reminders/data/boot_entry.dart';
import 'features/reminders/domain/desired_reminder.dart';
import 'features/reminders/presentation/providers/reminder_providers.dart';
import 'core/bikes/bike_repository.dart';
import 'features/fuel/data/fill_up_pull_coordinator.dart';
import 'features/fuel/data/fill_up_pull_source.dart';
import 'features/fuel/data/fill_up_repository.dart';
import 'features/maintenance/data/service_pull_coordinator.dart';
import 'features/maintenance/data/service_pull_source.dart';
import 'features/maintenance/data/document_pull_coordinator.dart';
import 'features/maintenance/data/document_pull_source.dart';
import 'features/maintenance/domain/models/vehicle_document.dart';
import 'features/maintenance/domain/reminder_calculator.dart';
import 'features/fuel/data/restore_coordinator.dart';
import 'features/fuel/domain/models/restore_state.dart';
import 'features/maintenance/presentation/providers/maintenance_providers.dart';
import 'features/auth/presentation/widgets/auth_chrome.dart';
import 'features/maintenance/presentation/screens/add_bike_screen.dart';
import 'core/database/database_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/maintenance/presentation/screens/maintenance_debug_screen.dart';
import 'features/rides/data/ride_task_handler.dart';
import 'features/rides/presentation/providers/ride_providers.dart';
import 'features/rides/presentation/screens/rides_history_screen.dart';
import 'home_dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Before anything reads or writes Firestore. See the function's own doc
  // comment for why the cache is off (T-102 criterion 3).
  configureFirestore();
  // T-301 Slice 2 cutover: the production drain writes through the backend
  // adapter instead of direct Firestore. Scoped override (not a provider
  // edit) so the seam stays visible here at the composition root: fuel
  // providers cannot import the auth-owned backend writer (Rules.md §8),
  // and tests constructing their own containers are unaffected.
  // Until the Worker deploys, pushes stay pending by design (local-first
  // reads unaffected); see t301SyncEndpoint.
  final container = ProviderContainer(
    overrides: [
      syncQueueProcessorProvider.overrideWith(
        (ref) => SyncQueueProcessor(
          ref.watch(appDatabaseProvider),
          ref.watch(syncWriterProvider),
          backendWriter: ref.watch(backendSyncWriterProvider),
        ),
      ),
      // Fill-up odometer synchronization: after a fill-up commits locally,
      // reconcile the fill-up's bike odometer (Firestore) when the reading
      // is newer. Cross-feature wiring lives here at the composition root
      // (Rules.md §8): fuel never imports maintenance. Best-effort — an
      // offline Firestore update throws, and that must never turn an
      // already-saved (offline-capable) fill-up into an error: the next
      // successful save re-evaluates the same monotonic rule, so the sync
      // is self-healing.
      fillUpRepositoryProvider.overrideWith(
        (ref) => FillUpRepository(
          ref.watch(appDatabaseProvider),
          onSyncEnqueued: ref.read(syncTriggerProvider).requestDrain,
          onFillUpCommitted:
              ({
                required ownerUid,
                required bikeId,
                required odometerKm,
              }) async {
                try {
                  await ref
                      .read(bikeRepositoryProvider)
                      .updateCurrentOdometer(
                        uid: ownerUid,
                        bikeId: bikeId,
                        odometerKm: odometerKm,
                      );
                } catch (e) {
                  debugPrint('odometer sync skipped for $bikeId: $e');
                }
              },
        ),
      ),
    ],
  );
  await container.read(authRepositoryProvider).initialize();
  // Legacy fill-up timestamp repair (offset-less backend serialization era):
  // idempotent source-data fix, safe to run on every startup. Best-effort
  // and awaited before first frame so history never flashes the shifted
  // date; a repair failure must never block launch.
  try {
    await container
        .read(fillUpRepositoryProvider)
        .repairLegacyOffsetShiftedTimestamps();
  } catch (e) {
    debugPrint('legacy timestamp repair skipped: $e');
  }
  // T-315: persist the headless boot entrypoint's callback handle for
  // the native BootReceiver (platform plumbing only — not reminder
  // settings, which live in Drift). Fire-and-forget: boot registration
  // must never block first frame.
  unawaited(_persistReminderBootCallback());
  // T-401: recording-service init (idempotent) + background-fix
  // delivery. Fixes resolve the active ride inside the recorder; the
  // service carries no ride state, and a dropped fix is a track gap,
  // never a crash.
  initRecordingService();
  FlutterForegroundTask.addTaskDataCallback((data) {
    if (data is! Map) {
      debugPrint('T-401: dropping non-map fix payload.');
      return;
    }
    unawaited(
      container
          .read(rideRecorderProvider)
          .handleFixMap(Map<String, Object?>.from(data))
          .then((persisted) {
            // Event-driven health refresh, never a poll: a persisted
            // point means the counts the panel shows are stale, so the
            // two autoDispose providers re-read once. A dropped fix
            // changes nothing on screen by design.
            if (persisted) {
              container.invalidate(activeRideProvider);
              container.invalidate(recordingServiceRunningProvider);
            }
          }),
    );
  });
  runApp(
    UncontrolledProviderScope(container: container, child: const MainStndApp()),
  );
}

/// Stores the `reminderBootEntry` callback handle where the native
/// BootReceiver looks for it (SharedPreferences file, `flutter.`-prefixed
/// key). Missing handle simply means boot restore stays dormant.
Future<void> _persistReminderBootCallback() async {
  try {
    final handle = PluginUtilities.getCallbackHandle(reminderBootEntry);
    if (handle == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('reminder_boot_callback', handle.toRawHandle());
  } catch (_) {
    // Best-effort: foreground scheduling is unaffected.
  }
}

class MainStndApp extends StatelessWidget {
  const MainStndApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MainStnd',
      debugShowCheckedModeBanner: false,
      theme: buildMainStndTheme(),
      home: const _AuthGate(),
    );
  }
}

/// Routes based on auth state. Reading userProfileBootstrapProvider here is
/// what makes automatic `/users/{uid}` creation actually happen on sign-in.
class _AuthGate extends ConsumerWidget {
  const _AuthGate();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userProfileBootstrapProvider);
    final authState = ref.watch(authStateChangesProvider);
    return authState.when(
      data: (user) {
        // Reference data is refreshed from here, not from main(): every one of
        // the three collections is gated on an authenticated request by
        // firestore.rules, so this must not fire before sign-in -- hence
        // inside the signed-in branch rather than at the top of build like
        // userProfileBootstrapProvider above, which tolerates running signed
        // out. core/sync cannot watch auth state for itself either, because
        // the pre-commit hook makes any core/ -> features/ import an error,
        // so the composition root does the wiring. It is a plain
        // FutureProvider, so it runs once per launch however often this
        // rebuilds.
        if (user != null) {
          ref.watch(referenceDataRefreshProvider);
        }
        if (user == null) {
          // No AppBar: the LoginScreen paints one continuous background
          // from the status-bar area down, with its own branding.
          return const Scaffold(
            backgroundColor: AppColors.loginBackground,
            body: LoginScreen(),
          );
        }
        // Email/password users must verify their email before anything
        // else: unverified accounts route to Firebase link verification,
        // never to username setup or the dashboard. Google and other
        // federated users skip this entirely (their email arrives
        // already trusted). This branch only runs inside ordinary
        // authenticated routing and never clears rider data or the
        // session.
        final email = user.email;
        if (user.isEmailPasswordUser && email != null) {
          final verifiedAsync = ref.watch(emailVerifiedProvider(user.uid));
          return verifiedAsync.when(
            data: (verified) {
              if (!verified) {
                // No AppBar: VerifyEmailScreen paints one continuous
                // background with its own branding, like LoginScreen.
                // T-315: the guarded sign-out hook stays wired so
                // scheduled notifications cancel before the wipe.
                return Scaffold(
                  backgroundColor: AppColors.loginBackground,
                  body: Center(
                    child: VerifyEmailScreen(
                      uid: user.uid,
                      email: email,
                      onBeforeSignOut: () => ref
                          .read(reminderSchedulerProvider)
                          .cancelForUser(user.uid),
                    ),
                  ),
                );
              }
              return _usernameGate(ref, user.uid);
            },
            loading: () => const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
            error: (err, stack) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "We couldn't check your verification status. "
                      'Please try again.',
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () =>
                          ref.invalidate(emailVerifiedProvider(user.uid)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        // First-time Google users have no MainStnd username yet: route
        // them to username setup. Returning users (username present) go
        // straight to the dashboard. Auth state stays the source of
        // truth — no manual flags, no manual navigation.
        return _usernameGate(ref, user.uid);
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, stack) =>
          Scaffold(body: Center(child: Text('Auth error: $err'))),
    );
  }

  /// Username → dashboard routing shared by every verified-or-federated
  /// sign-in. Extracted so the email-verification branch above reuses it
  /// instead of duplicating gate logic.
  Widget _usernameGate(WidgetRef ref, String uid) {
    final usernameAsync = ref.watch(usernameProvider(uid));
    return usernameAsync.when(
      data: (username) {
        if (username == null || username.isEmpty) {
          // No AppBar: UsernameScreen paints one continuous background
          // with its own branding, like LoginScreen.
          return Scaffold(
            backgroundColor: AppColors.loginBackground,
            body: UsernameScreen(uid: uid),
          );
        }
        // Keyed by uid so a sign-in change remounts (fresh coordinators,
        // fresh restore) instead of reusing the previous session's state.
        return _SignedInHome(key: ValueKey(uid), uid: uid);
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, stack) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "We couldn't load your profile. "
                'Please try again.',
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.invalidate(usernameProvider(uid)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Signed-in home -- watches the user's bikes and routes accordingly.
///
/// This is the composition root for the bike flow. It is the one place allowed
/// to know both features, so maintenance takes the uid and the
/// defaultBikeId-update callback as arguments instead of importing
/// `auth_providers.dart` for them (T-111).
///
/// T-110 is wired here for the same reason: the transition needs a fact and a
/// wipe from the database and an action from auth. Phase 2's dirty check lives
/// in `core`, so the cross-feature question Phase 1 had to ask is gone -- what
/// remains is composition, which is this file's job.
/// Gathers desired reminders for [uid] from current providers and
/// reconciles them through the reminder scheduler (T-315).
///
/// Top-level (not a State method) so every composition-root trigger —
/// session-home init/resume, settings saves, purchase-date saves —
/// shares one implementation. Never throws: every per-bike read is
/// guarded so one bad bike cannot block the others, and an empty bike
/// list SKIPS the run entirely — offline Firestore emits [] (T-302),
/// which must never be mistaken for "no bikes, cancel everything".
Future<void> reconcileRemindersFor(WidgetRef ref, String uid) async {
  try {
    final bikes = ref.read(bikesStreamProvider(uid)).valueOrNull;
    if (bikes == null || bikes.isEmpty) return;
    final db = ref.read(appDatabaseProvider);
    final settings = await ref
        .read(reminderSettingsRepositoryProvider)
        .load(uid);
    final now = DateTime.now();
    final desired = <DesiredReminder>[];

    List<UnresolvedBikeCaptureRow>? captures;
    List<VehicleRow>? vehicles;
    if (settings.coverageEnabled) {
      captures = await db.select(db.unresolvedBikeCaptures).get();
      if (captures.isNotEmpty) {
        vehicles = await db.select(db.vehicles).get();
      }
    }

    for (final bike in bikes) {
      try {
        if (settings.serviceEnabled) {
          final status = await ref.read(
            nextServiceReminderProvider((uid: uid, bikeId: bike.bikeId)).future,
          );
          final reminder = status is ServiceKnown ? status.reminder : null;
          if (reminder != null) {
            final bikeLabel =
                await ref.read(
                  vehicleDisplayNameProvider(bike.vehicleId).future,
                ) ??
                'your bike';
            final item = buildServiceDesired(
              uid: uid,
              bikeId: bike.bikeId,
              bikeLabel: bikeLabel,
              serviceNumber: reminder.scheduleEntry.serviceNumber,
              serviceLabel: reminder.scheduleEntry.serviceLabel,
              kmRemaining: reminder.kmRemaining,
              daysRemaining: reminder.daysRemaining,
              isOverdue: reminder.urgency == ReminderUrgency.overdue,
              isEstimated: !reminder.anchor.fromHistory,
              leadDays: settings.serviceLeadDays,
              now: now,
              serviceType: reminder.scheduleEntry.serviceType,
            );
            if (item != null) desired.add(item);
          }
        }
        final insuranceOn = settings.insuranceEnabled;
        final pucOn = settings.pucEnabled;
        if (insuranceOn || pucOn) {
          final docs = await ref.read(
            documentsStreamProvider((uid: uid, bikeId: bike.bikeId)).future,
          );
          for (final doc in docs) {
            final isInsurance = doc.type == DocumentType.insurance;
            if (isInsurance && !insuranceOn) continue;
            if (!isInsurance && !pucOn) continue;
            if (doc.type != DocumentType.insurance &&
                doc.type != DocumentType.puc) {
              continue;
            }
            desired.add(
              buildDocumentDesired(
                uid: uid,
                bikeId: bike.bikeId,
                documentId: doc.id,
                isInsurance: isInsurance,
                typeLabel: doc.type.label,
                expiryDate: doc.expiryDate,
                leadDays: isInsurance
                    ? settings.insuranceLeadDays
                    : settings.pucLeadDays,
                now: now,
              ),
            );
          }
        }
      } catch (_) {
        // One bad bike must not block the others; its reminders stay
        // as last reconciled until readable again.
        continue;
      }
    }

    if (settings.coverageEnabled && captures != null && vehicles != null) {
      for (final capture in captures) {
        final resolved = vehicles.any(
          (v) =>
              v.brand.trim().toLowerCase() ==
                  capture.brand.trim().toLowerCase() &&
              v.model.trim().toLowerCase() ==
                  capture.model.trim().toLowerCase(),
        );
        if (resolved) {
          desired.add(
            ReminderCopy.coverage(
              uid: uid,
              captureId: capture.id,
              brand: capture.brand,
              model: capture.model,
              fireAt: now,
            ),
          );
        }
      }
    }

    await ref.read(reminderSchedulerProvider).reconcile(uid, desired);
  } catch (e) {
    debugPrint('T-315 reconcile skipped: $e');
  }
}

class _SignedInHome extends ConsumerStatefulWidget {
  const _SignedInHome({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<_SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends ConsumerState<_SignedInHome>
    with WidgetsBindingObserver {
  String? _signOutRefusal;
  bool _signingOut = false;

  /// The three foreground outbound-sync triggers for this signed-in session
  /// (T-201 D4). Created here because only the composition root can bind the
  /// uid into the drain callback (T-201 D6) and reach the fuel providers.
  late final SyncDrainCoordinator _coordinator;

  /// Inbound fill-up pull for this session (T-301 Slice 3). Built here for
  /// the same composition reason: bike enumeration lives in core/bikes and
  /// the session check in auth, and only this file may reach both. Reads
  /// Firestore directly (D301-B7); failures are contained (watermark only
  /// advances inside committed transactions).
  late final FillUpPullCoordinator _pullCoordinator;

  /// Inbound service-record pull for this session (T-305). Same
  /// composition reason as the fill-up pull; wired into the restore
  /// orchestrator's optional service leg.
  late final ServicePullCoordinator _servicePullCoordinator;

  /// Inbound document pull for this session (T-311). Same composition
  /// reason; wired into the restore orchestrator's optional document leg.
  late final DocumentPullCoordinator _documentPullCoordinator;

  /// Fresh-device restore for this sign-in (T-302 Slice 2). Observes the
  /// coordinator's ChangeNotifier to rebuild on state transitions; the
  /// coordinator itself joins repeated starts into one run.
  late final RestoreCoordinator _restoreCoordinator;

  /// Defense-in-depth guard for automatic Firestore one-shots (reconcile,
  /// pulls). Session-scoped: a fresh instance per sign-in means scopes
  /// never leak across users. Skipped runs are safe no-ops (watermarks
  /// persist; schedulers re-read live state on the next trigger).
  final FirestoreRateLimiter _rateLimiter = FirestoreRateLimiter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The drain closure captures widget.uid, so the coordinator never reads
    // current auth (T-201 D6). The processor is app-scoped, so its per-uid
    // single-flight (T-201 D5) coalesces overlapping triggers.
    final db = ref.read(appDatabaseProvider);
    Future<List<String>> listBikeIds(String uid) => ref
        .read(bikeRepositoryProvider)
        .watchAll(uid)
        .first
        .then((bikes) => bikes.map((b) => b.bikeId).toList());
    String? currentUid() => ref.read(authRepositoryProvider).currentUser?.uid;
    _pullCoordinator = FillUpPullCoordinator(
      db: db,
      pullPage: firestoreFillUpPage,
      listBikeIds: listBikeIds,
      currentUid: currentUid,
    );
    _servicePullCoordinator = ServicePullCoordinator(
      db: db,
      pullPage: firestoreServicePage,
      listBikeIds: listBikeIds,
      currentUid: currentUid,
    );
    _documentPullCoordinator = DocumentPullCoordinator(
      db: db,
      pullPage: firestoreDocumentPage,
      listBikeIds: listBikeIds,
      currentUid: currentUid,
    );
    _restoreCoordinator = RestoreCoordinator(
      hydrator: ref.read(referenceDataHydratorProvider),
      pullCoordinator: _pullCoordinator,
      pullServiceBike: (uid, bikeId) =>
          _servicePullCoordinator.pullBike(uid, bikeId),
      pullDocumentBike: (uid, bikeId) =>
          _documentPullCoordinator.pullBike(uid, bikeId),
      // Server-confirmed bike discovery (T-302 Slice 5 fix): the restore
      // requires a server-confirmed snapshot because an offline Firestore
      // stream can emit an empty snapshot when no local Firestore
      // persistence exists; unconfirmed empty state must never become
      // completedEmpty. Source.server throws when unreachable (never a
      // silent []), and the coordinator bounds the read: either outcome
      // lands in restore state, never in a false empty.
      snapshotBikes: (uid) =>
          ref.read(bikeRepositoryProvider).fetchBikesFromServer(uid),
      isReferencePresent: () async =>
          (await db.select(db.vehicles).get()).isNotEmpty,
      currentUid: currentUid,
    );
    _restoreCoordinator.addListener(_onRestoreState);
    // Fire-and-forget: outcomes (including failure) land in
    // _restoreCoordinator.state, which rebuilds this widget below.
    // Signed-out states never reach this widget (see _AuthGate), so a
    // restore always starts for exactly one authenticated uid.
    _restoreCoordinator.start(widget.uid);
    // T-402: killed-session recovery. A clean stop always finalizes,
    // so any ride still marked recording is an orphan from a dead
    // session — mark it interrupted. Only when no recording service
    // is running (a live service means the session survived). What
    // happens next is the rider's explicit choice in the Rides tab,
    // never automatic here.
    unawaited(_recoverInterruptedRides());
    _coordinator = SyncDrainCoordinator(
      drain: () =>
          ref.read(syncQueueProcessorProvider).processPending(widget.uid),
      // Urgent leg for resume / connectivity-restoration / initial drains:
      // an explicit reachability moment re-probes immediately instead of
      // waiting out the retry backoff. Same uid binding (T-201 D6); the
      // debounced enqueue leg above keeps the window so an unreachable
      // backend is not hammered by user-paced writes.
      urgentDrain: () => ref
          .read(syncQueueProcessorProvider)
          .processPending(widget.uid, bypassBackoff: true),
      localWriteTrigger: ref.read(syncTriggerProvider),
      // A fresh sign-in drains any backlog immediately instead of waiting
      // out the first 30 s poll interval.
      drainOnStart: true,
      // Inbound pulls are idempotent re-reads: a skipped pull loses
      // nothing (watermarks persist) and the next trigger re-evaluates.
      // The outbound drain above is NEVER gated — queued writes must not
      // be delayed by this guard.
      onPull: () {
        if (!_rateLimiter.tryAcquire(
          scope: widget.uid,
          operation: FirestoreRateOps.pull,
        )) {
          debugPrint('pull skipped by rate limiter');
          return Future.value();
        }
        return _pullCoordinator.pullForUid(widget.uid);
      },
    );
    _coordinator.start();
    // T-315: post-write trigger doubling as the reminder trigger — every
    // local write that enqueues sync work also re-evaluates reminder
    // schedules (debounced inside reconcile via the scheduler's
    // single-flight). Purchase-date and settings saves wire explicitly
    // below; they enqueue no sync work of their own.
    ref.read(syncTriggerProvider).addListener(_onLocalWriteForReminders);
    // First evaluation for this session; safe to skip when bikes are not
    // yet loaded (later triggers re-run it).
    unawaited(_reconcileReminders());
    // T-315: reference-data trigger. The catalog hydrates once per launch
    // (referenceDataRefreshProvider, watched from _AuthGate); a new or
    // corrected rule/vehicle can move or resolve a reminder, so reconcile
    // again once hydration lands. Reads stay live — nothing is pinned.
    ref.read(referenceDataRefreshProvider.future).then((_) {
      _reconcileReminders();
    }, onError: (_) {});
  }

  /// SyncTrigger listener: re-evaluate reminder schedules after local
  /// writes (T-315 post-write trigger). Fire-and-forget; the scheduler
  /// single-flights overlapping runs and never throws to listeners.
  void _onLocalWriteForReminders() {
    unawaited(_reconcileReminders());
  }

  /// T-402 killed-session recovery for this session (see initState).
  /// Never throws: a failed check leaves last session's rows exactly
  /// as they were for the next launch.
  Future<void> _recoverInterruptedRides() async {
    try {
      if (await FlutterForegroundTask.isRunningService) return;
      await ref.read(rideRepositoryProvider).recoverInterruptedRides();
      if (!mounted) return;
      ref.invalidate(interruptedRidesProvider);
    } catch (e) {
      debugPrint('T-402 recovery skipped: $e');
    }
  }

  /// Gathers desired reminders for this session from current providers
  /// and reconciles them through the reminder scheduler (T-315).
  ///
  /// Never throws (a throw would surface in initState/resume paths):
  /// every per-bike read is guarded so one bad bike cannot block the
  /// others, and an empty bike list SKIPS the run entirely — offline
  /// Firestore emits [] (T-302), which must never be mistaken for "no
  /// bikes, cancel everything".
  /// Delegates to the top-level [reconcileRemindersFor] so the bike-list
  /// home (settings entry, purchase saves) can trigger the same run.
  /// Automatic triggers pass through the rate limiter; explicit user
  /// saves call [reconcileRemindersFor] directly and are never throttled.
  Future<void> _reconcileReminders() {
    if (!mounted) return Future.value();
    if (!_rateLimiter.tryAcquire(
      scope: widget.uid,
      operation: FirestoreRateOps.reconcile,
    )) {
      debugPrint('reconcile skipped by rate limiter');
      return Future.value();
    }
    return reconcileRemindersFor(ref, widget.uid);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Trigger 2: an app resume drains immediately (T-201 D4).
    if (state == AppLifecycleState.resumed) _coordinator.onResume();
    // T-315: resume also re-evaluates reminder schedules.
    if (state == AppLifecycleState.resumed) {
      unawaited(_reconcileReminders());
    }
  }

  @override
  void dispose() {
    // The session-scoped triggers end with the session (T-201 D6).
    WidgetsBinding.instance.removeObserver(this);
    _restoreCoordinator.removeListener(_onRestoreState);
    _coordinator.dispose();
    try {
      ref.read(syncTriggerProvider).removeListener(_onLocalWriteForReminders);
    } catch (_) {
      // Provider already gone with the scope; nothing to detach.
    }
    super.dispose();
  }

  void _onRestoreState() {
    if (mounted) setState(() {});
  }

  Future<void> _updateDefaultBikeId(String bikeId) {
    return ref
        .read(userProfileRepositoryProvider)
        .updateDefaultBikeId(widget.uid, bikeId);
  }

  Future<void> _signOut() async {
    setState(() {
      _signingOut = true;
      _signOutRefusal = null;
    });
    // No outbound drain may run during the wipe/sign-out sequence (T-201 D6).
    // A successful sign-out unmounts this widget, so dispose() finalises it;
    // a refused sign-out restarts the triggers below.
    _coordinator.stop();
    // T-315: cancel this owner's scheduled notifications BEFORE the
    // guarded wipe (cancel needs the snapshot rows the wipe deletes).
    // Settings are NOT cancelled here: a refused sign-out must leave
    // them exactly as they were, and the successful wipe clears them
    // via clearRiderData. Derived schedules rebuild on next reconcile.
    try {
      await ref.read(reminderSchedulerProvider).cancelForUser(widget.uid);
    } catch (_) {
      // Cancellation is best-effort here; the wipe below still removes
      // the snapshot rows, and a stale plugin schedule is replaced on
      // next reconcile by same-id semantics.
    }
    try {
      final db = ref.read(appDatabaseProvider);
      final auth = ref.read(authRepositoryProvider);

      // T-110 Phase 2: the guard owns the sequence (dirty-check -> abort if
      // dirty -> clearRiderData -> Firebase signOut). Both database workers are
      // non-acquiring, so D3b holds: exactly one runRiderWrite acquisition,
      // held until signOut completes (or throws).
      final guard = SignOutGuard(
        dirtyRiderData: () => db.dirtyRiderData(widget.uid),
        clearRiderData: () => db.clearRiderData(ownerUid: widget.uid),
        signOut: auth.signOut,
      );
      final result = await db.runRiderWrite(guard.call);

      if (!mounted) return;
      if (result.refusal != null) {
        // Sign-out refused: the session continues, so the triggers resume.
        _coordinator.start();
        setState(() => _signOutRefusal = result.refusal);
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bikesAsync = ref.watch(bikesStreamProvider(widget.uid));
    final defaultBikeIdAsync = ref.watch(
      defaultBikeIdStreamProvider(widget.uid),
    );

    return bikesAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('MainStnd')),
        body: Center(child: Text('Error loading bikes: $err')),
      ),
      data: (bikes) {
        final restore = _restoreCoordinator.state;

        // T-302 Slice 2: the restore gate sits ahead of all bike routing.
        // Until the restore completes, neither the bike list nor the
        // "no bikes" home may render: both would present a partial or
        // empty snapshot as final.
        if (restore.status == RestoreStatus.failed) {
          return _RestoreFailedScreen(
            message: restore.error ?? 'Restore failed.',
            signingOut: _signingOut,
            onRetry: () => _restoreCoordinator.start(widget.uid),
            onSignOut: _signOut,
          );
        }
        if (!restore.isComplete) {
          return _RestoreProgressScreen(state: restore);
        }

        final String? defaultBikeId = defaultBikeIdAsync.valueOrNull;

        // No bikes -- go directly to Add Bike.
        if (bikes.isEmpty) {
          return _NoBikesHome(
            uid: widget.uid,
            updateDefaultBikeId: _updateDefaultBikeId,
            signingOut: _signingOut,
            signOutRefusal: _signOutRefusal,
            onSignOut: _signOut,
          );
        }

        // Has bikes -- show bike list.
        return _BikeListHome(
          uid: widget.uid,
          bikes: bikes,
          defaultBikeId: defaultBikeId,
          updateDefaultBikeId: _updateDefaultBikeId,
          signingOut: _signingOut,
          signOutRefusal: _signOutRefusal,
          onSignOut: _signOut,
        );
      },
    );
  }
}

/// Shown while the fresh-device restore runs (T-302 Slice 2).
///
/// Distinct on purpose from both the loading spinner (auth/stream arrival)
/// and the no-bikes home (genuinely empty account): this screen means
/// history may still be arriving. Stage text names the current work;
/// counts are completed bikes, never fabricated percentages.
/// Shown while the fresh-device restore runs (T-302 Slice 2).
///
/// Distinct on purpose from both the loading spinner (auth/stream arrival)
/// and the no-bikes home (genuinely empty account): this screen means
/// history may still be arriving.
///
/// Visual-only redesign: the restore state still drives *when* this screen
/// shows and hides, but nothing technical (bike/document IDs, counts,
/// stages) is displayed anymore.
class _RestoreProgressScreen extends StatefulWidget {
  const _RestoreProgressScreen({required this.state});

  /// Retained so the existing restore wiring is untouched; the UI no
  /// longer renders any of its technical detail.
  final RestoreState state;

  @override
  State<_RestoreProgressScreen> createState() => _RestoreProgressScreenState();
}

class _RestoreProgressScreenState extends State<_RestoreProgressScreen>
    with SingleTickerProviderStateMixin {
  /// One slow loop drives the staggered tool particles; only that small
  /// subtree rebuilds on tick, and the controller ends with this screen.
  /// The bike itself never moves.
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.loginBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  // Top branding, consistent with the rest of the app.
                  const Column(
                    children: [
                      _RestoreLogo(),
                      SizedBox(height: 10),
                      Text(
                        'MainStnd',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(flex: 2),
                  // Center: stationary bike with small maintenance tools
                  // emerging from behind it and floating away. No card,
                  // no spinner, no motion on the bike itself.
                  _RestoreTools(animation: _controller),
                  const Spacer(flex: 3),
                  // Friendly status toward the lower portion.
                  const Text(
                    'Restoring your bikes...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Getting everything ready for your ride',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFF9AA3AB)),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stationary amber bike with small maintenance tools emerging from
/// behind it and floating away on staggered loops.
///
/// One shared controller tick; the static bike icon is passed as the
/// animation child so it is built once and never moves. No new packages.
class _RestoreTools extends StatelessWidget {
  const _RestoreTools({required this.animation});

  final Animation<double> animation;

  /// Tool, drift direction, and size. Material icons only, kept small.
  static const _specs = [
    _ToolSpec(Icons.build, Offset(0.8, -0.8), 17.0),
    _ToolSpec(Icons.handyman, Offset(-0.8, -0.8), 17.0),
    _ToolSpec(Icons.plumbing, Offset(1.0, -0.1), 16.0),
    _ToolSpec(Icons.settings, Offset(0.7, 0.7), 18.0),
    _ToolSpec(Icons.circle, Offset(-0.9, 0.2), 10.0),
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, bike) {
        final t = animation.value;
        return SizedBox(
          width: 200,
          height: 200,
          child: Stack(
            alignment: Alignment.center,
            children: [
              bike!,
              for (var i = 0; i < _specs.length; i++) _particle(t, i),
            ],
          ),
        );
      },
      child: const Icon(Icons.two_wheeler, color: Color(0xFFFFCD00), size: 64),
    );
  }

  /// One tool on its staggered loop: pops out small from behind the bike,
  /// grows slightly while drifting outward, then fades away.
  Widget _particle(double t, int index) {
    final spec = _specs[index];
    final p = (t + index / _specs.length) % 1.0;
    final fadeIn = (p / 0.15).clamp(0.0, 1.0);
    final fadeOut = 1.0 - ((p - 0.6) / 0.4).clamp(0.0, 1.0);
    final opacity = fadeIn * fadeOut * 0.9;
    if (opacity <= 0.01) return const SizedBox.shrink();
    final grow = 0.55 + 0.45 * (p / 0.3).clamp(0.0, 1.0);
    final eased = p * p * (3 - 2 * p);
    final distance = 14.0 + 54.0 * eased;
    return Transform.translate(
      offset: spec.direction * distance,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: grow,
          child: Icon(
            spec.icon,
            color: const Color(0xFFD9E1EA),
            size: spec.size,
          ),
        ),
      ),
    );
  }
}

class _ToolSpec {
  const _ToolSpec(this.icon, this.direction, this.size);

  final IconData icon;
  final Offset direction;
  final double size;
}

class _RestoreLogo extends StatelessWidget {
  const _RestoreLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0xFFFFCD00),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(Icons.two_wheeler, color: Color(0xFF192230), size: 28),
    );
  }
}

/// Shown when restore fails (T-302 Slice 2). Names the failure, offers a
/// retry that rejoins the idempotent run, and keeps sign-out reachable so
/// a failed restore can never trap the rider.
class _RestoreFailedScreen extends StatelessWidget {
  const _RestoreFailedScreen({
    required this.message,
    required this.signingOut,
    required this.onRetry,
    required this.onSignOut,
  });

  final String message;
  final bool signingOut;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MainStnd'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: signingOut ? 'Signing out...' : 'Sign out',
            onPressed: signingOut ? null : onSignOut,
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not finish restoring your history.\n$message',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown when the user has no bikes. Presents Add Bike directly with a
/// sign-out button and developer debug access.
class _NoBikesHome extends StatefulWidget {
  const _NoBikesHome({
    required this.uid,
    required this.updateDefaultBikeId,
    required this.signingOut,
    required this.signOutRefusal,
    required this.onSignOut,
  });

  final String uid;
  final Future<void> Function(String) updateDefaultBikeId;
  final bool signingOut;
  final String? signOutRefusal;
  final VoidCallback onSignOut;

  @override
  State<_NoBikesHome> createState() => _NoBikesHomeState();
}

class _NoBikesHomeState extends State<_NoBikesHome>
    with SingleTickerProviderStateMixin {
  /// Same slow wheel rotation as the auth screens (shared widget, own
  /// controller; only the wheel subtrees rebuild on tick).
  late final AnimationController _wheelController;

  /// Guards the Add Bike push against rapid double-taps (plain field, no
  /// setState: nothing visual changes).
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _wheelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wheelSize = (MediaQuery.sizeOf(context).shortestSide * 0.72).clamp(
      200.0,
      320.0,
    );
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: Stack(
        children: [
          // Same decorative wheels as the auth screens, behind the UI.
          // Pushed toward the edges so only part of each wheel shows and
          // neither competes with the card.
          Positioned(
            top: -wheelSize * 0.58,
            right: -wheelSize * 0.58,
            child: SpinningWheel(animation: _wheelController, size: wheelSize),
          ),
          Positioned(
            bottom: -wheelSize * 0.6,
            left: -wheelSize * 0.6,
            child: SpinningWheel(
              animation: _wheelController,
              size: wheelSize * 1.15,
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: authCardDecoration(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AuthColors.accent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Icon(
                              Icons.two_wheeler,
                              color: AuthColors.onAccent,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Welcome to MainStnd!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AuthColors.primaryText,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Add your first bike to get started.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AuthColors.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () async {
                              if (_navigating) return;
                              _navigating = true;
                              try {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AddBikeScreen(
                                      uid: widget.uid,
                                      updateDefaultBikeId:
                                          widget.updateDefaultBikeId,
                                      // Navigation home is owned by
                                      // AddBikeScreen itself (its own live
                                      // context): this context may be
                                      // unmounted by the stream emission
                                      // the save causes.
                                    ),
                                  ),
                                );
                              } finally {
                                _navigating = false;
                              }
                            },
                            style: authPrimaryButtonStyle(),
                            child: const Text('Add Bike'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: widget.signingOut
                              ? null
                              : widget.onSignOut,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AuthColors.muted,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Sign out'),
                        ),
                        if (widget.signOutRefusal != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              widget.signOutRefusal!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AuthColors.errorText,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Developer debug access without a header: subtle overlay kept
          // clear of the card. Preserves maintenance_debug_screen.
          if (kDebugMode)
            Positioned(
              top: 4,
              right: 4,
              child: SafeArea(
                child: IconButton(
                  icon: const Icon(Icons.bug_report),
                  color: Colors.white.withValues(alpha: 0.6),
                  tooltip: 'Debug tools',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MaintenanceDebugScreen(uid: widget.uid),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shown when the user already has bikes. Renders the HomeDashboardScreen and
/// adds the fill-up, reminder-settings, sign-out and developer debug access
/// in the app bar. Phase-4 seams (Rides tab builder, purchase-date
/// reconcile) stay wired here at the composition root.
class _BikeListHome extends ConsumerStatefulWidget {
  const _BikeListHome({
    required this.uid,
    required this.bikes,
    required this.defaultBikeId,
    required this.updateDefaultBikeId,
    required this.signingOut,
    required this.signOutRefusal,
    required this.onSignOut,
  });

  final String uid;
  final List<Bike> bikes;
  final String? defaultBikeId;
  final Future<void> Function(String) updateDefaultBikeId;
  final bool signingOut;
  final String? signOutRefusal;
  final VoidCallback onSignOut;

  @override
  ConsumerState<_BikeListHome> createState() => _BikeListHomeState();
}

class _BikeListHomeState extends ConsumerState<_BikeListHome> {
  /// The resolution key the prompt was last shown for. Guards against
  /// re-showing on every rebuild; reset once resolved.
  String? _resolutionShownFor;

  /// True while the resolution prompt is on screen. A dismissed-without-
  /// resolving prompt must re-arm (see [_maybeShowResolution]), because
  /// the shown-guard alone would suppress it forever.
  bool _dialogOpen = false;

  /// T-304 D7: the default bike is sold (or its document is gone). The
  /// explicit resolution flow takes precedence over the D2 fallback: no
  /// silent reassignment, no silent `bikes.first` switch.
  bool get _needsResolution => defaultNeedsResolution(
    bikes: widget.bikes,
    defaultBikeId: widget.defaultBikeId,
  );

  /// What the prompt was last shown for. Composite key (default + active
  /// set), so a second sale while resolved state is pending re-triggers
  /// rather than reusing a stale decision.
  String get _resolutionKey {
    final activeIds = availableBikes(widget.bikes).map((b) => b.bikeId);
    return '${widget.defaultBikeId}|${activeIds.join(',')}';
  }

  /// Schedules the D7 blocking prompt when needed. Safe to call on every
  /// build: it shows at most once per resolution key, never re-shows after
  /// a genuine resolution, and re-arms if the prompt closes unresolved
  /// (e.g. system back button) while resolution is still needed.
  void _maybeShowResolution(BuildContext context) {
    if (!_needsResolution) {
      _resolutionShownFor = null;
      return;
    }
    if (_dialogOpen || _resolutionShownFor == _resolutionKey) return;
    _resolutionShownFor = _resolutionKey;
    _dialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _dialogOpen = false;
        return;
      }
      _showResolutionDialog(context).then((_) {
        _dialogOpen = false;
        // Closed without resolving (system back): allow re-show on the
        // next build instead of suppressing the prompt forever.
        if (mounted && _needsResolution) {
          _resolutionShownFor = null;
          setState(() {});
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    final bikes = widget.bikes;
    final defaultBikeId = widget.defaultBikeId;

    _maybeShowResolution(context);

    // No AppBar: the header is a transparent row inside
    // HomeDashboardScreen, over the single shared background layer (blue +
    // wheels), so no header strip or seam is possible.
    return Scaffold(
      backgroundColor: AppColors.loginBackground,
      body: HomeDashboardScreen(
        uid: uid,
        bikes: bikes,
        defaultBikeId: defaultBikeId,
        updateDefaultBikeId: widget.updateDefaultBikeId,
        signingOut: widget.signingOut,
        signOutRefusal: widget.signOutRefusal,
        onSignOut: widget.onSignOut,
        // T-401: the Rides tab content. Built here because only
        // the composition root may construct across features.
        ridesTabBuilder: (bikeId) => RidesHistoryScreen(
          bikeId: bikeId,
          uid: uid,
        ),
        // The Fuel tab content, for the same reason: the bike detail
        // screen never imports the fuel feature.
        fuelTabBuilder: (bikeId) => FuelTab(bikeId: bikeId),
        // T-315: purchase-date saves re-evaluate reminder schedules.
        onPurchaseDateSaved: () => reconcileRemindersFor(ref, uid),
        // T-315: settings saves from the header re-evaluate schedules.
        onReminderSaved: () => reconcileRemindersFor(ref, uid),
      ),
    );
  }

  /// T-304 D7/D8 blocking resolution prompt. Non-dismissible: the user
  /// must pick an unsold bike or add a new one. The stream remains the
  /// source of truth -- this dialog only writes `defaultBikeId` and
  /// closes once the stream no longer needs resolution.
  Future<void> _showResolutionDialog(BuildContext context) async {
    final uid = widget.uid;
    // Guards the Add Bike push against rapid double-taps.
    var navigating = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      // barrierDismissible:false does not block the system back button;
      // PopScope does. A silently dismissed prompt would leave a sold
      // default with no resolution path (T-304 D7).
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Choose your active bike'),
          content: SizedBox(
            width: double.maxFinite,
            // Live stream, not the snapshot from when the prompt opened:
            // a second sale while this prompt is up must immediately
            // remove that bike from the choices (T-304 defect fix). The
            // shared availableBikes filter applies on every rebuild.
            child: Consumer(
              builder: (context, ref, _) {
                final bikesAsync = ref.watch(bikesStreamProvider(uid));
                final bikes = bikesAsync.valueOrNull ?? widget.bikes;
                final available = availableBikes(bikes);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your selected bike was marked as sold. '
                      'Pick which bike to use from now on. '
                      'The sold bike keeps all its history.',
                    ),
                    const SizedBox(height: 12),
                    if (available.isEmpty)
                      const Text(
                        'No other bikes yet. Add a new bike to continue.',
                      )
                    else
                      for (final bike in available)
                        ListTile(
                          title: Text(
                            bike.registrationNumber ?? bike.vehicleId,
                          ),
                          onTap: () async {
                            await widget.updateDefaultBikeId(bike.bikeId);
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          },
                        ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                if (navigating) return;
                navigating = true;
                try {
                  await Navigator.of(dialogContext).push(
                    MaterialPageRoute(
                      builder: (_) => AddBikeScreen(
                        uid: uid,
                        updateDefaultBikeId: widget.updateDefaultBikeId,
                        // AddBike sets the new bike as default, then pops
                        // itself home (its own live context), which also
                        // closes this prompt behind it.
                      ),
                    ),
                  );
                } finally {
                  navigating = false;
                }
              },
              child: const Text('Add new bike'),
            ),
          ],
        ),
      ),
    );
  }
}
