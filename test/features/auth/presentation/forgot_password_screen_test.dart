import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_failure.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/features/auth/presentation/screens/forgot_password_screen.dart';

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo()
      : super(
          firebaseAuth: _FakeFirebaseAuth(),
          googleSignIn: _FakeGoogleSignIn(),
        );

  int resetCalls = 0;
  String? lastResetEmail;
  Object? resetError;
  Completer<void>? gate;

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    resetCalls++;
    lastResetEmail = email;
    if (gate != null) await gate!.future;
    if (resetError != null) throw resetError!;
  }
}

/// Fixed-frame settle instead of pumpAndSettle: the auth wheels rotate
/// infinitely, so settle would time out by design.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpScreen(WidgetTester tester, _FakeAuthRepo repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: ForgotPasswordScreen())),
    ),
  );
  await _settle(tester);
}

Future<void> _submit(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField), email);
  await tester.scrollUntilVisible(
    find.text('Send reset email'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text('Send reset email'));
  await _settle(tester);
}

void main() {
  testWidgets('renders the forgot-password form', (tester) async {
    await _pumpScreen(tester, _FakeAuthRepo());

    expect(find.text('Reset password'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Send reset email'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('empty email shows validation, Firebase not called', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpScreen(tester, repo);

    await _submit(tester, '');

    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(repo.resetCalls, 0);
    expect(find.text('Check your email'), findsNothing);
  });

  testWidgets('malformed email shows validation, Firebase not called', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpScreen(tester, repo);

    await _submit(tester, 'not-an-email');

    expect(find.text("That email address doesn't look valid."), findsOneWidget);
    expect(repo.resetCalls, 0);
  });

  testWidgets('loading prevents duplicate submission', (tester) async {
    final repo = _FakeAuthRepo()..gate = Completer<void>();
    await _pumpScreen(tester, repo);

    await tester.enterText(find.byType(TextField), 'rider@example.com');
    await tester.scrollUntilVisible(
      find.text('Send reset email'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // While loading the button shows a spinner instead of text: tap by
    // type so both taps target the same button.
    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    // Still loading: the button is disabled, a second tap cannot resubmit.
    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    expect(repo.resetCalls, 1);

    repo.gate!.complete();
    await _settle(tester);
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('successful request shows confirmation with next steps', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpScreen(tester, repo);

    await _submit(tester, 'rider@example.com');

    expect(repo.resetCalls, 1);
    expect(repo.lastResetEmail, 'rider@example.com');
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('Back to sign in'), findsOneWidget);
  });

  testWidgets('unknown address shows the same confirmation (no enumeration)', (
    tester,
  ) async {
    final repo = _FakeAuthRepo()
      ..resetError = const AuthFailure(
        code: 'invalid-credential',
        message: 'Incorrect email or password.',
      );
    await _pumpScreen(tester, repo);

    await _submit(tester, 'nobody@example.com');

    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('Incorrect email or password.'), findsNothing);
  });

  testWidgets('network failure shows a user-facing error, form intact', (
    tester,
  ) async {
    final repo = _FakeAuthRepo()
      ..resetError = const AuthFailure(
        code: 'network-request-failed',
        message: 'Network error. Check your connection and try again.',
      );
    await _pumpScreen(tester, repo);

    await _submit(tester, 'rider@example.com');

    expect(
      find.text('Network error. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text('Check your email'), findsNothing);
    // Raw exception text never surfaces; form stays usable.
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Send reset email'), findsOneWidget);
  });

  testWidgets('back-to-login navigation pops the screen', (tester) async {
    final repo = _FakeAuthRepo();
    // Push the screen as a real route so pop() has somewhere to go.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ForgotPasswordScreen(),
                  ),
                ),
                child: const Text('open reset'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open reset'));
    await _settle(tester);
    expect(find.text('Reset password'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Sign in'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Sign in'));
    // Pop transition outlasts one settle window; pump until it completes.
    for (var i = 0; i < 3; i++) {
      await _settle(tester);
    }

    expect(find.text('Reset password'), findsNothing);
    expect(find.text('open reset'), findsOneWidget);
  });
}
