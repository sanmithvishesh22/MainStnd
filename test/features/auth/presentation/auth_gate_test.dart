// AuthGate routing tests through the real app root.
//
// Verifies the authoritative chain (Firebase Auth state →
// authStateChangesProvider → AuthGate → signed-out / verify-email / username-setup /
// dashboard) without touching Firebase: providers are overridden with
// scripted streams. The returning-user leg (username present →
// _SignedInHome) exercises pre-existing, unchanged dashboard wiring, so
// it is intentionally not pumped here (it needs path_provider/Drift and
// live coordinators); the extracted _usernameGate call it routes through
// is byte-identical to the pre-OTP code path.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/core/sync/reference_data_hydrator.dart';
import 'package:mainstnd/features/auth/domain/auth_user.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/main.dart';

const _user = AuthUser(uid: 'uid-1', email: 'rider@example.com');

Future<void> _pumpApp(
  WidgetTester tester, {
  AuthUser? user,
  String? username,
  bool? emailVerified,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateChangesProvider.overrideWith((ref) => Stream.value(user)),
        // Side-effect providers that would otherwise reach Firestore.
        userProfileBootstrapProvider.overrideWith((ref) async {}),
        referenceDataRefreshProvider.overrideWith((ref) async {}),
        if (user != null)
          usernameProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(username)),
        if (user != null && emailVerified != null)
          emailVerifiedProvider(
            user.uid,
          ).overrideWith((ref) async => emailVerified),
      ],
      child: const MainStndApp(),
    ),
  );
  await _settle(tester);
}

/// Fixed-frame settle instead of pumpAndSettle: the signed-out LoginScreen
/// wheels rotate infinitely, so settle would time out by design.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('signed out shows login, never dashboard or username setup', (
    tester,
  ) async {
    await _pumpApp(tester, user: null);

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Set up your profile'), findsNothing);
  });

  testWidgets('signed-out login offers email sign-in and account creation', (
    tester,
  ) async {
    await _pumpApp(tester, user: null);

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('signed in without username shows username setup', (
    tester,
  ) async {
    await _pumpApp(tester, user: _user, username: null);

    expect(find.text('Set up your profile'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
  });

  testWidgets('signed in without username shows it even with empty profile', (
    tester,
  ) async {
    await _pumpApp(tester, user: _user, username: '');

    expect(find.text('Set up your profile'), findsOneWidget);
  });

  testWidgets('unverified email/password user sees email verification', (
    tester,
  ) async {
    const emailUser = AuthUser(
      uid: 'uid-1',
      email: 'rider@example.com',
      isEmailPasswordUser: true,
    );
    // Username exists: verification must still come first.
    await _pumpApp(
      tester,
      user: emailUser,
      username: 'rider1',
      emailVerified: false,
    );

    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.text('Set up your profile'), findsNothing);
    expect(find.text('Continue with Google'), findsNothing);
  });

  testWidgets('verified email/password user without username sees setup', (
    tester,
  ) async {
    const emailUser = AuthUser(
      uid: 'uid-1',
      email: 'rider@example.com',
      isEmailPasswordUser: true,
    );
    await _pumpApp(
      tester,
      user: emailUser,
      username: null,
      emailVerified: true,
    );

    expect(find.text('Set up your profile'), findsOneWidget);
    expect(find.text('Verify your email'), findsNothing);
  });

  testWidgets('Google user skips email verification entirely', (tester) async {
    const googleUser = AuthUser(
      uid: 'uid-1',
      email: 'rider@gmail.com',
      isEmailPasswordUser: false,
    );
    await _pumpApp(tester, user: googleUser, username: null);

    expect(find.text('Set up your profile'), findsOneWidget);
    expect(find.text('Verify your email'), findsNothing);
  });
}
