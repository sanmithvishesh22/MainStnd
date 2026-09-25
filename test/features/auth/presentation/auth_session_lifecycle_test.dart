// Auth-session lifecycle tests for auth-gated Firestore stream providers.
//
// Regression coverage for the proven D2 failure: plain (non-autoDispose)
// stream providers survived Firebase sign-out, their orphaned Firestore
// listens were re-evaluated with null auth (PERMISSION_DENIED), and the
// latched error poisoned the next sign-in with the same uid.
//
// These tests drive a minimal harness mirroring _AuthGate (auth state →
// watch the three gated streams) through sign-in → error → sign-out →
// re-sign-in using scripted streams, and prove each transition creates a
// fresh listener with no retained state. No Firebase, no Firestore.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/bikes/bike_repository.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/data/user_profile_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_user.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/features/maintenance/presentation/providers/maintenance_providers.dart';

const _user = AuthUser(uid: 'uid-1', email: 'rider@example.com');

Bike _bike(String id) =>
    Bike(bikeId: id, vehicleId: 'vehicle-1', currentOdometer: 1000);

class _FakeFirestore extends Fake implements FirebaseFirestore {}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {}

/// Fake bike repo: every watchAll call opens a fresh scripted stream and
/// records subscriptions/cancellations, so tests observe listener
/// lifetime directly.
class _FakeBikes extends BikeRepository {
  _FakeBikes() : super(firestore: _FakeFirestore());

  int watchCount = 0;
  int cancelCount = 0;
  final List<StreamController<List<Bike>>> controllers = [];

  @override
  Stream<List<Bike>> watchAll(String uid) {
    watchCount++;
    final controller = StreamController<List<Bike>>();
    controllers.add(controller);
    controller.onCancel = () => cancelCount++;
    return controller.stream;
  }
}

/// Fake profile repo with independently scripted username/defaultBikeId
/// streams, one fresh controller per watch call.
class _FakeProfiles extends UserProfileRepository {
  _FakeProfiles() : super(firestore: _FakeFirestore());

  int usernameWatches = 0;
  int usernameCancels = 0;
  final List<StreamController<String?>> usernameControllers = [];

  int defaultWatches = 0;
  int defaultCancels = 0;
  final List<StreamController<String?>> defaultControllers = [];

  @override
  Stream<String?> watchUsername(String uid) {
    usernameWatches++;
    final controller = StreamController<String?>();
    usernameControllers.add(controller);
    controller.onCancel = () => usernameCancels++;
    return controller.stream;
  }

  @override
  Stream<String?> watchDefaultBikeId(String uid) {
    defaultWatches++;
    final controller = StreamController<String?>();
    defaultControllers.add(controller);
    controller.onCancel = () => defaultCancels++;
    return controller.stream;
  }
}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo(this.authStream)
    : super(
        firebaseAuth: _FakeFirebaseAuth(),
        googleSignIn: _FakeGoogleSignIn(),
      );

  final StreamController<AuthUser?> authStream;

  @override
  Stream<AuthUser?> get authStateChanges => authStream.stream;
}

/// Minimal harness mirroring _AuthGate: signed out → login text;
/// signed in → the three auth-gated streams, each with its own
/// loading/data/error rendering.
class _Harness extends ConsumerWidget {
  const _Harness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateChangesProvider);
    return auth.when(
      data: (user) {
        if (user == null) return const Text('LOGIN');
        final bikes = ref.watch(bikesStreamProvider(user.uid));
        final username = ref.watch(usernameProvider(user.uid));
        final def = ref.watch(defaultBikeIdStreamProvider(user.uid));
        return Column(
          children: [
            bikes.when(
              data: (b) => Text('bikes:${b.map((e) => e.bikeId).join(',')}'),
              loading: () => const Text('bikes:loading'),
              error: (e, _) => const Text('bikes:error'),
            ),
            username.when(
              data: (u) => Text('username:$u'),
              loading: () => const Text('username:loading'),
              error: (e, _) => const Text('username:error'),
            ),
            def.when(
              data: (d) => Text('default:$d'),
              loading: () => const Text('default:loading'),
              error: (e, _) => const Text('default:error'),
            ),
          ],
        );
      },
      loading: () => const Text('auth:loading'),
      error: (e, _) => const Text('auth:error'),
    );
  }
}

void main() {
  late StreamController<AuthUser?> authStream;
  late _FakeBikes bikes;
  late _FakeProfiles profiles;

  setUp(() {
    authStream = StreamController<AuthUser?>();
    bikes = _FakeBikes();
    profiles = _FakeProfiles();
    addTearDown(() async {
      await authStream.close();
      for (final c in bikes.controllers) {
        if (!c.isClosed) await c.close();
      }
      for (final c in profiles.usernameControllers) {
        if (!c.isClosed) await c.close();
      }
      for (final c in profiles.defaultControllers) {
        if (!c.isClosed) await c.close();
      }
    });
  });

  Future<void> pumpHarness(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo(authStream)),
          bikeRepositoryProvider.overrideWithValue(bikes),
          userProfileRepositoryProvider.overrideWithValue(profiles),
        ],
        child: const MaterialApp(home: Scaffold(body: _Harness())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sign-in creates listeners; sign-out disposes them; '
      're-sign-in gets fresh listeners with no stale error', (tester) async {
    await pumpHarness(tester);

    // 1. Signed out: no gated listeners exist.
    authStream.add(null);
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
    expect(bikes.watchCount, 0);

    // 2. Sign in: one fresh listener per gated stream.
    authStream.add(_user);
    await tester.pumpAndSettle();
    expect(bikes.watchCount, 1);
    expect(profiles.usernameWatches, 1);
    expect(profiles.defaultWatches, 1);
    bikes.controllers.last.add([_bike('bike-1')]);
    profiles.usernameControllers.last.add('rider1');
    profiles.defaultControllers.last.add('bike-1');
    await tester.pumpAndSettle();
    expect(find.text('bikes:bike-1'), findsOneWidget);
    expect(find.text('username:rider1'), findsOneWidget);
    expect(find.text('default:bike-1'), findsOneWidget);

    // 3. Previous-session failure on every stream (the proven
    // PERMISSION_DENIED shape): all three show error.
    final denied = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
    );
    bikes.controllers.last.addError(denied);
    profiles.usernameControllers.last.addError(denied);
    profiles.defaultControllers.last.addError(denied);
    await tester.pumpAndSettle();
    expect(find.text('bikes:error'), findsOneWidget);
    expect(find.text('username:error'), findsOneWidget);
    expect(find.text('default:error'), findsOneWidget);

    // 4. Sign out: login shows AND every gated listener is cancelled.
    // This is the exact D2 transition — orphaned listens must die here
    // instead of surviving to be re-evaluated with null auth.
    authStream.add(null);
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
    expect(bikes.cancelCount, 1);
    expect(profiles.usernameCancels, 1);
    expect(profiles.defaultCancels, 1);

    // 5. Same uid signs in again: brand-new listener instances, and the
    // previous session's errors are gone — fresh data flows.
    authStream.add(_user);
    await tester.pumpAndSettle();
    expect(bikes.watchCount, 2);
    expect(profiles.usernameWatches, 2);
    expect(profiles.defaultWatches, 2);
    bikes.controllers.last.add([_bike('bike-1'), _bike('bike-2')]);
    profiles.usernameControllers.last.add('rider1');
    profiles.defaultControllers.last.add('bike-2');
    await tester.pumpAndSettle();
    expect(find.text('bikes:bike-1,bike-2'), findsOneWidget);
    expect(find.text('username:rider1'), findsOneWidget);
    expect(find.text('default:bike-2'), findsOneWidget);
    expect(find.text('bikes:error'), findsNothing);
    expect(find.text('username:error'), findsNothing);
    expect(find.text('default:error'), findsNothing);

    // 6. Repeated cycle stays clean: sign out disposes again, third
    // sign-in works.
    authStream.add(null);
    await tester.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
    expect(bikes.cancelCount, 2);
    authStream.add(_user);
    await tester.pumpAndSettle();
    expect(bikes.watchCount, 3);
    bikes.controllers.last.add([_bike('bike-9')]);
    profiles.usernameControllers.last.add('rider1');
    profiles.defaultControllers.last.add('bike-9');
    await tester.pumpAndSettle();
    expect(find.text('bikes:bike-9'), findsOneWidget);
  });
}
