import 'dart:async';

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
import 'core/sync/sync_drain_coordinator.dart';
import 'core/sync/sync_queue_processor.dart';
import 'features/auth/domain/sign_out_guard.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/username_screen.dart';
import 'features/auth/presentation/screens/verify_email_screen.dart';
import 'features/fuel/presentation/providers/fuel_providers.dart';
import 'features/reminders/data/boot_entry.dart';
import 'features/reminders/domain/desired_reminder.dart';
import 'features/reminders/presentation/providers/reminder_providers.dart';
import 'features/reminders/presentation/screens/reminder_settings_screen.dart';
import 'core/bikes/bike_repository.dart';
import 'features/fuel/data/fill_up_pull_coordinator.dart';
import 'features/fuel/data/fill_up_pull_source.dart';
import 'features/maintenance/data/service_pull_coordinator.dart';
import 'features/maintenance/data/service_pull_source.dart';
import 'features/maintenance/data/document_pull_coordinator.dart';
import 'features/maintenance/data/document_pull_source.dart';
import 'features/maintenance/domain/models/vehicle_document.dart';
import 'features/maintenance/domain/reminder_calculator.dart';
import 'features/fuel/data/restore_coordinator.dart';
import 'features/fuel/domain/models/restore_state.dart';
import 'features/maintenance/presentation/providers/maintenance_providers.dart';
import 'features/maintenance/presentation/screens/add_bike_screen.dart';
import 'features/maintenance/presentation/screens/bike_list_screen.dart';
import 'core/database/database_provider.dart';
import 'features/fuel/presentation/screens/fill_up_entry_screen.dart';
import 'features/maintenance/presentation/screens/maintenance_debug_screen.dart';
import 'features/rides/data/ride_task_handler.dart';
import 'features/rides/presentation/providers/ride_providers.dart';
import 'features/rides/presentation/screens/ride_recording_panel.dart';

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
    ],
  );
  await container.read(authRepositoryProvider).initialize();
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
          .handleFixMap(Map<String, Object?>.from(data)),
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
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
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
          return Scaffold(
            appBar: AppBar(title: const Text('MainStnd')),
            body: const Center(child: LoginScreen()),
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
                return Scaffold(
                  appBar: AppBar(title: const Text('MainStnd')),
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
                    const Text("We couldn't check your verification status. "
                        'Please try again.'),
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
          return Scaffold(
            appBar: AppBar(title: const Text('MainStnd')),
            body: Center(child: UsernameScreen(uid: uid)),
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
              const Text("We couldn't load your profile. "
                  'Please try again.'),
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
    final settings =
        await ref.read(reminderSettingsRepositoryProvider).load(uid);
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
          final status = await ref
              .read(
                nextServiceReminderProvider(
                  (uid: uid, bikeId: bike.bikeId),
                ).future,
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
            );
            if (item != null) desired.add(item);
          }
        }
        final insuranceOn = settings.insuranceEnabled;
        final pucOn = settings.pucEnabled;
        if (insuranceOn || pucOn) {
          final docs = await ref
              .read(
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
    String? currentUid() =>
        ref.read(authRepositoryProvider).currentUser?.uid;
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
    _coordinator = SyncDrainCoordinator(
      drain: () =>
          ref.read(syncQueueProcessorProvider).processPending(widget.uid),
      localWriteTrigger: ref.read(syncTriggerProvider),
      onPull: () => _pullCoordinator.pullForUid(widget.uid),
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
  Future<void> _reconcileReminders() {
    if (!mounted) return Future.value();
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
        clearRiderData: db.clearRiderData,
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
class _RestoreProgressScreen extends StatelessWidget {
  const _RestoreProgressScreen({required this.state});

  final RestoreState state;

  String get _message {
    switch (state.stage) {
      case RestoreStage.reference:
        return 'Loading reference data…';
      case RestoreStage.bikes:
        return 'Finding your bikes…';
      case RestoreStage.fillUps:
        final total = state.totalBikes;
        final done = state.completedBikes.length;
        final bike = state.currentBikeId;
        if (bike != null && total != null) {
          return 'Restoring $bike… ($done of $total bikes)';
        }
        return 'Restoring your history…';
      case null:
        return 'Preparing restore…';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MainStnd')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(_message, textAlign: TextAlign.center),
          ],
        ),
      ),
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
class _NoBikesHome extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MainStnd'),
        actions: [
          // Developer debug access -- preserves maintenance_debug_screen.
          IconButton(
            icon: const Icon(Icons.bug_report),
            tooltip: 'Debug tools',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MaintenanceDebugScreen(uid: uid),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Welcome to MainStnd!\n\nAdd your first bike to get started.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AddBikeScreen(
                    uid: uid,
                    updateDefaultBikeId: updateDefaultBikeId,
                    onBikeAdded: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              child: const Text('Add Bike'),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: signingOut ? null : onSignOut,
              child: const Text('Sign out'),
            ),
            if (signOutRefusal != null)
              Padding(
                padding: const EdgeInsets.only(top: 12, left: 24, right: 24),
                child: Text(
                  signOutRefusal!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shown when the user already has bikes. Delegates to BikeListScreen and
/// adds the sign-out button and developer debug access in the app bar.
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bikes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.local_gas_station),
            tooltip: 'Log fill-up',
            // Composition root resolves the target bike (Rules.md Section 8):
            // _SignedInHome routes the empty-bike case elsewhere, so bikes is
            // non-empty here; prefer the rider's default, else the first
            // active bike. Never a sold bike (T-304 D7). When no active
            // bike exists the D7/D8 prompt is already blocking, so offer
            // Add Bike instead of a fill-up with no target.
            onPressed: () {
              final bikeId = effectiveActiveBikeId(
                bikes: bikes,
                defaultBikeId: defaultBikeId,
              );
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => bikeId == null
                      ? AddBikeScreen(
                          uid: uid,
                          updateDefaultBikeId: widget.updateDefaultBikeId,
                          onBikeAdded: (_) => Navigator.of(context).pop(),
                        )
                      : FillUpEntryScreen(uid: uid, bikeId: bikeId),
                ),
              );
            },
          ),
          // Developer debug access.
          IconButton(
            icon: const Icon(Icons.bug_report),
            tooltip: 'Debug tools',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MaintenanceDebugScreen(uid: uid),
              ),
            ),
          ),
          // Reminder settings (T-315).
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Reminder settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ReminderSettingsScreen(
                  uid: uid,
                  onSaved: () => reconcileRemindersFor(ref, uid),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: widget.signingOut ? 'Signing out...' : 'Sign out',
            onPressed: widget.signingOut ? null : widget.onSignOut,
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.signOutRefusal != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                widget.signOutRefusal!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          Expanded(
            child: BikeListScreen(
              uid: uid,
              defaultBikeId: defaultBikeId,
              bikes: bikes,
              updateDefaultBikeId: widget.updateDefaultBikeId,
              onPurchaseDateSaved: () => reconcileRemindersFor(ref, uid),
              // T-401: the Rides tab content. Built here because only
              // the composition root may construct across features.
              ridesTabBuilder: (bikeId) =>
                  RideRecordingPanel(bikeId: bikeId),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AddBikeScreen(
              uid: uid,
              updateDefaultBikeId: widget.updateDefaultBikeId,
              onBikeAdded: (_) => Navigator.of(context).pop(),
            ),
          ),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }

  /// T-304 D7/D8 blocking resolution prompt. Non-dismissible: the user
  /// must pick an unsold bike or add a new one. The stream remains the
  /// source of truth -- this dialog only writes `defaultBikeId` and
  /// closes once the stream no longer needs resolution.
  Future<void> _showResolutionDialog(BuildContext context) async {
    final uid = widget.uid;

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
              onPressed: () {
                Navigator.of(dialogContext).push(
                  MaterialPageRoute(
                    builder: (_) => AddBikeScreen(
                      uid: uid,
                      updateDefaultBikeId: widget.updateDefaultBikeId,
                      // AddBike sets the new bike as default; then close
                      // the resolution prompt behind it.
                      onBikeAdded: (_) {
                        Navigator.of(dialogContext).pop();
                        Navigator.of(dialogContext).pop();
                      },
                    ),
                  ),
                );
              },
              child: const Text('Add new bike'),
            ),
          ],
        ),
      ),
    );
  }
}
