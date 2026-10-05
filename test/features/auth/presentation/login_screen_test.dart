// LoginScreen widget tests.
//
// The repository is faked by subclassing AuthRepository and overriding
// only signInWithGoogle (project convention: hand-written fakes).
// Auth state routing itself belongs to _AuthGate and is covered by the
// app-level routing tests; here we verify the screen calls the
// repository, surfaces friendly errors, and never navigates itself.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_failure.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/features/auth/presentation/screens/login_screen.dart';

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {}

class _FakeUserCredential extends Fake implements UserCredential {}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo({this.behavior = _Behavior.success})
    : super(
        firebaseAuth: _FakeFirebaseAuth(),
        googleSignIn: _FakeGoogleSignIn(),
      );

  _Behavior behavior;
  int calls = 0;
  int emailCalls = 0;
  Object? emailError;

  @override
  Future<UserCredential?> signInWithGoogle() async {
    calls++;
    switch (behavior) {
      case _Behavior.success:
        // A real credential: session established, gate routes (covered
        // by the app-level routing tests), so no note appears here.
        return _FakeUserCredential();
      case _Behavior.cancelled:
        return null;
      case _Behavior.failure:
        throw const AuthFailure(
          code: 'unknownError',
          message: 'Google sign-in failed. Please try again.',
        );
    }
  }

  @override
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    emailCalls++;
    if (emailError != null) throw emailError!;
    return _FakeUserCredential();
  }
}

enum _Behavior { success, cancelled, failure }

Future<void> _pumpLogin(WidgetTester tester, _FakeAuthRepo repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: LoginScreen())),
    ),
  );
  await _settle(tester);
}

/// Fixed-frame settle instead of pumpAndSettle: the LoginScreen wheels
/// rotate infinitely, so settle would time out by design. A few fixed
/// frames flush async work and finish finite transitions (dialogs,
/// navigation) while the wheels keep turning.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('renders Continue with Google', (tester) async {
    await _pumpLogin(tester, _FakeAuthRepo());

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('tap invokes the repository once', (tester) async {
    final repo = _FakeAuthRepo();
    await _pumpLogin(tester, repo);

    await tester.scrollUntilVisible(
      find.text('Continue with Google'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue with Google'));
    await _settle(tester);

    expect(repo.calls, 1);
    // The screen never navigates itself; it stays put.
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('cancellation shows a gentle note, no scary error', (
    tester,
  ) async {
    final repo = _FakeAuthRepo(behavior: _Behavior.cancelled);
    await _pumpLogin(tester, repo);

    await tester.scrollUntilVisible(
      find.text('Continue with Google'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue with Google'));
    await _settle(tester);

    expect(find.text('Google sign-in was cancelled.'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('failure shows the friendly message', (tester) async {
    final repo = _FakeAuthRepo(behavior: _Behavior.failure);
    await _pumpLogin(tester, repo);

    await tester.scrollUntilVisible(
      find.text('Continue with Google'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue with Google'));
    await _settle(tester);

    expect(
      find.text('Google sign-in failed. Please try again.'),
      findsOneWidget,
    );
  });

  Future<void> enterEmailPassword(
    WidgetTester tester,
    String email,
    String password,
  ) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), email);
    await tester.enterText(fields.at(1), password);
    await tester.tap(find.text('Sign in'));
    await _settle(tester);
  }

  testWidgets('invalid email blocks submission before Firebase', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpLogin(tester, repo);

    await enterEmailPassword(tester, 'not-an-email', 'password123');

    expect(find.text("That email address doesn't look valid."), findsOneWidget);
    expect(repo.emailCalls, 0);
  });

  testWidgets('empty password blocks submission before Firebase', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpLogin(tester, repo);

    await enterEmailPassword(tester, 'rider@example.com', '');

    expect(find.text('Enter your password.'), findsOneWidget);
    expect(repo.emailCalls, 0);
  });

  testWidgets('valid credentials invoke Firebase sign-in', (tester) async {
    final repo = _FakeAuthRepo();
    await _pumpLogin(tester, repo);

    await enterEmailPassword(tester, 'rider@example.com', 'password123');

    expect(repo.emailCalls, 1);
    // Routing belongs to _AuthGate; the screen stays put.
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('invalid credential shows the friendly error', (tester) async {
    final repo = _FakeAuthRepo()
      ..emailError = const AuthFailure(
        code: 'invalid-credential',
        message: 'Incorrect email or password.',
      );
    await _pumpLogin(tester, repo);

    await enterEmailPassword(tester, 'rider@example.com', 'wrongpass');

    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(repo.emailCalls, 1);
  });

  testWidgets('network failure shows the friendly error', (tester) async {
    final repo = _FakeAuthRepo()
      ..emailError = const AuthFailure(
        code: 'network-request-failed',
        message: 'Network error. Check your connection and try again.',
      );
    await _pumpLogin(tester, repo);

    await enterEmailPassword(tester, 'rider@example.com', 'password123');

    expect(
      find.text('Network error. Check your connection and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('Create account navigates to the signup screen', (tester) async {
    await _pumpLogin(tester, _FakeAuthRepo());

    // The redesigned screen scrolls on short viewports; bring the link
    // into view exactly as a user would before tapping it.
    await tester.scrollUntilVisible(
      find.text('Create account'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Create account'));
    await _settle(tester);

    expect(find.text('Create account'), findsWidgets);
    // Signup form fields distinguish the pushed route from login.
    expect(find.text('Confirm password'), findsOneWidget);
  });
}
