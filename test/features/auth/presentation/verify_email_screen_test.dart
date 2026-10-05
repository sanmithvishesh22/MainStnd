// VerifyEmailScreen widget tests.
//
// Fakes follow project convention (hand-written, subclass-and-override).
// AuthRepository is faked for sendEmailVerification/refreshEmailVerified/
// signOut; the database is a real in-memory Drift instance so the T-110
// guarded sign-out path runs for real. Routing onward belongs to _AuthGate
// (covered by app-level tests); here we verify the check/resend/cooldown/
// sign-out behaviors and friendly error states.

import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mainstnd/core/database/app_database.dart';
import 'package:mainstnd/core/database/database_provider.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_failure.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/features/auth/presentation/screens/verify_email_screen.dart';

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo()
    : super(
        firebaseAuth: _FakeFirebaseAuth(),
        googleSignIn: _FakeGoogleSignIn(),
      );

  int verificationSends = 0;
  Object? sendError;
  bool verified = false;
  Object? refreshError;
  int signOutCalls = 0;

  @override
  Future<void> sendEmailVerification() async {
    verificationSends++;
    if (sendError != null) throw sendError!;
  }

  @override
  Future<bool> refreshEmailVerified() async {
    if (refreshError != null) throw refreshError!;
    return verified;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

Future<void> _pumpVerify(
  WidgetTester tester,
  _FakeAuthRepo repo,
  AppDatabase db,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: VerifyEmailScreen(uid: 'uid-1', email: 'rider@example.com'),
        ),
      ),
    ),
  );
  await _settle(tester);
}

/// Fixed-frame settle instead of pumpAndSettle: the verification wheels
/// rotate infinitely, so settle would time out by design.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Waits for the sign-out flow's real Drift I/O to land.
///
/// NativeDatabase.memory() round-trips a background isolate on wall-clock
/// time with no scheduled test frames, so plain pump() loops never let the
/// write land — assertions race the write and the late write fires after
/// teardown, breaking the runner channel (same shape as
/// fill_up_entry_screen_test). Each round yields wall-clock via a
/// delay-only runAsync, then pumps to rebuild; bounded (20 x 200ms) and
/// exits early once [done] holds. All DB reads stay outside runAsync.
Future<void> _waitForSignOut(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 20 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  }
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  testWidgets('renders title, email, and all three actions', (tester) async {
    await _pumpVerify(tester, _FakeAuthRepo(), db);

    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.textContaining('rider@example.com'), findsWidgets);
    expect(find.text("Check verification"), findsOneWidget);
    expect(find.text('Resend verification email'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('verified check passes silently when Firebase confirms', (
    tester,
  ) async {
    final repo = _FakeAuthRepo()..verified = true;
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text("Check verification"));
    await _settle(tester);

    // No error: routing onward belongs to _AuthGate.
    expect(find.textContaining('Not verified yet'), findsNothing);
    expect(find.textContaining('unavailable'), findsNothing);
  });

  testWidgets('unverified check keeps rider with a clear message', (
    tester,
  ) async {
    final repo = _FakeAuthRepo()..verified = false;
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text("Check verification"));
    await _settle(tester);

    expect(find.textContaining('Not verified yet'), findsOneWidget);
  });

  testWidgets('check failure shows the friendly message', (tester) async {
    final repo = _FakeAuthRepo()
      ..refreshError = const AuthFailure(
        code: 'network-request-failed',
        message: 'Network error. Check your connection and try again.',
      );
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text("Check verification"));
    await _settle(tester);

    expect(
      find.text('Network error. Check your connection and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('resend success shows status and starts cooldown', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text('Resend verification email'));
    await _settle(tester);

    expect(repo.verificationSends, 1);
    expect(
      find.text('Verification link sent to rider@example.com.'),
      findsOneWidget,
    );
    // Cooldown active: countdown shown, second send blocked.
    expect(find.textContaining('Resend in'), findsOneWidget);
    await tester.tap(find.textContaining('Resend in'));
    await _settle(tester);
    expect(repo.verificationSends, 1);
  });

  testWidgets('resend failure shows the friendly error', (tester) async {
    final repo = _FakeAuthRepo()
      ..sendError = const AuthFailure(
        code: 'too-many-requests',
        message: 'Too many attempts. Please try again later.',
      );
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text('Resend verification email'));
    await _settle(tester);

    expect(
      find.text('Too many attempts. Please try again later.'),
      findsOneWidget,
    );
  });

  testWidgets('generic failure never leaks raw text', (tester) async {
    final repo = _FakeAuthRepo()
      ..sendError = Exception('boom: SECRET-TOKEN-123');
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text('Resend verification email'));
    await _settle(tester);

    expect(find.textContaining('SECRET-TOKEN-123'), findsNothing);
    expect(find.textContaining('boom'), findsNothing);
    expect(
      find.text('Verification service is unavailable. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('clean sign-out signs out with no error', (tester) async {
    final repo = _FakeAuthRepo();
    await _pumpVerify(tester, repo, db);

    await tester.tap(find.text('Sign out'));
    await tester.pump();
    await _waitForSignOut(tester, () => repo.signOutCalls == 1);

    expect(repo.signOutCalls, 1);
    expect(find.textContaining('unavailable'), findsNothing);
  });

  testWidgets('dirty sign-out refuses visibly and keeps the session', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpVerify(tester, repo, db);
    final now = DateTime.now();
    await tester.runAsync(
      () => db
          .into(db.syncQueueEntries)
          .insert(
            SyncQueueEntriesCompanion.insert(
              ownerUid: 'uid-1',
              entityType: 'fill_up',
              entityId: 'aaaaaaaa-bbbb-4ccc-dddd-eeeeeeeeeeee',
              parentPath: 'users/uid-1/bikes/bike-1',
              operation: 'create',
              syncStatus: 'pending',
              createdAt: now,
            ),
          ),
    );

    await tester.tap(find.text('Sign out'));
    await tester.pump();
    await _waitForSignOut(
      tester,
      () => find.textContaining('unavailable').evaluate().isNotEmpty,
    );

    // T-110 refusal surfaced; Firebase signOut never ran.
    expect(find.textContaining('unavailable'), findsOneWidget);
    expect(repo.signOutCalls, 0);
  });
}
