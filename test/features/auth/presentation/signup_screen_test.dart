// SignupScreen widget tests.
//
// Fakes follow project convention (hand-written, subclass-and-override).
// Routing onward belongs to _AuthGate (covered by app-level tests); here
// we verify validation gating, Firebase account creation, username
// persistence through the existing profile mechanism, friendly errors,
// and back navigation.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/data/user_profile_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_failure.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/features/auth/presentation/screens/signup_screen.dart';

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'new-uid-1';
}

class _FakeUserCredential extends Fake implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User? user;
}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo()
    : super(
        firebaseAuth: _FakeFirebaseAuth(),
        googleSignIn: _FakeGoogleSignIn(),
      );

  int signupCalls = 0;
  String? signupEmail;
  Object? signupError;
  bool nullUser = false;
  int googleCalls = 0;
  int verificationSends = 0;
  Object? verificationError;

  @override
  Future<void> sendEmailVerification() async {
    verificationSends++;
    if (verificationError != null) throw verificationError!;
  }

  @override
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    signupCalls++;
    signupEmail = email;
    if (signupError != null) throw signupError!;
    return _FakeUserCredential(nullUser ? null : _FakeUser());
  }

  @override
  Future<UserCredential?> signInWithGoogle() async {
    googleCalls++;
    return _FakeUserCredential(_FakeUser());
  }
}

class _FakeFirestore extends Fake implements FirebaseFirestore {}

class _FakeProfiles extends UserProfileRepository {
  _FakeProfiles() : super(firestore: _FakeFirestore());

  final List<(String, String)> saves = [];
  bool throwOnSave = false;

  @override
  Future<void> setUsername({
    required String uid,
    required String username,
  }) async {
    if (throwOnSave) throw Exception('firestore down');
    saves.add((uid, username));
  }
}

Future<void> _pumpSignup(
  WidgetTester tester,
  _FakeAuthRepo repo,
  _FakeProfiles profiles,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        userProfileRepositoryProvider.overrideWithValue(profiles),
      ],
      child: const MaterialApp(home: SignupScreen()),
    ),
  );
  await _settle(tester);
}

/// Fixed-frame settle instead of pumpAndSettle: the signup wheels rotate
/// infinitely, so settle would time out by design.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _fill(
  WidgetTester tester, {
  String username = 'sanmith',
  String email = 'rider@example.com',
  String password = 'password123',
  String confirm = 'password123',
}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), username);
  await tester.enterText(fields.at(1), email);
  await tester.enterText(fields.at(2), password);
  await tester.enterText(fields.at(3), confirm);
  await tester.scrollUntilVisible(
    find.widgetWithText(ElevatedButton, 'Create account'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
  await _settle(tester);
}

void main() {
  testWidgets('renders all signup fields and Google option', (tester) async {
    await _pumpSignup(tester, _FakeAuthRepo(), _FakeProfiles());

    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('invalid username blocks submission', (tester) async {
    final repo = _FakeAuthRepo();
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester, username: 'a b!');

    expect(
      find.text('Use only letters, numbers and underscores.'),
      findsOneWidget,
    );
    expect(repo.signupCalls, 0);
    expect(profiles.saves, isEmpty);
  });

  testWidgets('invalid email blocks submission', (tester) async {
    final repo = _FakeAuthRepo();
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester, email: 'not-an-email');

    expect(find.text("That email address doesn't look valid."), findsOneWidget);
    expect(repo.signupCalls, 0);
  });

  testWidgets('password mismatch blocks submission', (tester) async {
    final repo = _FakeAuthRepo();
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester, confirm: 'different123');

    expect(find.text("Passwords don't match."), findsOneWidget);
    expect(repo.signupCalls, 0);
    expect(profiles.saves, isEmpty);
  });

  testWidgets('valid signup creates Firebase account and stores username', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester);

    expect(repo.signupCalls, 1);
    expect(repo.signupEmail, 'rider@example.com');
    // Username stored through the existing profile mechanism, trimmed.
    expect(profiles.saves, [('new-uid-1', 'sanmith')]);
    // Firebase verification email requested once username persisted.
    expect(repo.verificationSends, 1);
  });

  testWidgets('duplicate email shows the friendly error', (tester) async {
    final repo = _FakeAuthRepo()
      ..signupError = const AuthFailure(
        code: 'email-already-in-use',
        message: 'An account already exists with this email.',
      );
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester);

    expect(
      find.text('An account already exists with this email.'),
      findsOneWidget,
    );
    expect(profiles.saves, isEmpty);
  });

  testWidgets('missing Firebase user never pretends signup succeeded', (
    tester,
  ) async {
    final repo = _FakeAuthRepo()..nullUser = true;
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester);

    expect(
      find.text("We couldn't complete signup. Please try again."),
      findsOneWidget,
    );
    expect(profiles.saves, isEmpty);
  });

  testWidgets('verification send failure is visible, account kept', (
    tester,
  ) async {
    final repo = _FakeAuthRepo()
      ..verificationError = const AuthFailure(
        code: 'too-many-requests',
        message: 'Too many attempts. Please try again later.',
      );
    final profiles = _FakeProfiles();
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester);

    // Account and username exist; only the email send failed. The rider
    // stays here with an actionable error — nothing is deleted and no
    // success is pretended.
    expect(repo.signupCalls, 1);
    expect(profiles.saves, [('new-uid-1', 'sanmith')]);
    expect(
      find.textContaining("We couldn't send the verification email"),
      findsOneWidget,
    );
    // Still on the signup screen (nothing popped).
    expect(find.text('Create account'), findsWidgets);
  });

  testWidgets('username save failure is reported visibly', (tester) async {
    final repo = _FakeAuthRepo();
    final profiles = _FakeProfiles()..throwOnSave = true;
    await _pumpSignup(tester, repo, profiles);

    await _fill(tester);

    // The Firebase account exists, so the message must say what
    // actually happened — and _AuthGate will route to UsernameScreen.
    expect(
      find.textContaining('Account created, but your username'),
      findsOneWidget,
    );
  });

  testWidgets('Continue with Google remains available on signup', (
    tester,
  ) async {
    final repo = _FakeAuthRepo();
    await _pumpSignup(tester, repo, _FakeProfiles());

    await tester.scrollUntilVisible(
      find.text('Continue with Google'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue with Google'));
    await _settle(tester);

    expect(repo.googleCalls, 1);
  });
}
