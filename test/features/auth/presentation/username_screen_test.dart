// UsernameScreen widget tests.
//
// The profile repository is faked by subclassing UserProfileRepository
// and overriding only setUsername. Routing onward belongs to _AuthGate
// (covered by app-level tests); here we verify validation, saving, and
// friendly error states.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/auth/data/user_profile_repository.dart';
import 'package:mainstnd/features/auth/presentation/providers/auth_providers.dart';
import 'package:mainstnd/features/auth/presentation/screens/username_screen.dart';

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

Future<void> _pumpUsername(WidgetTester tester, _FakeProfiles profiles) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [userProfileRepositoryProvider.overrideWithValue(profiles)],
      child: const MaterialApp(
        home: Scaffold(body: UsernameScreen(uid: 'uid-1')),
      ),
    ),
  );
  await _settle(tester);
}

/// Fixed-frame settle instead of pumpAndSettle: the profile wheels rotate
/// infinitely, so settle would time out by design.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _submit(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.text('Continue'));
  await _settle(tester);
}

void main() {
  testWidgets('renders the username prompt', (tester) async {
    await _pumpUsername(tester, _FakeProfiles());

    expect(find.text('MainStnd'), findsOneWidget);
    expect(find.text('Set up your profile'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('empty input shows validation error and saves nothing', (
    tester,
  ) async {
    final profiles = _FakeProfiles();
    await _pumpUsername(tester, profiles);

    await _submit(tester, '');

    expect(find.text('Choose a username to continue.'), findsOneWidget);
    expect(profiles.saves, isEmpty);
  });

  testWidgets('invalid input shows validation error and saves nothing', (
    tester,
  ) async {
    final profiles = _FakeProfiles();
    await _pumpUsername(tester, profiles);

    await _submit(tester, 'a b!');

    expect(
      find.text('Use only letters, numbers and underscores.'),
      findsOneWidget,
    );
    expect(profiles.saves, isEmpty);
  });

  testWidgets('valid username is trimmed and saved', (tester) async {
    final profiles = _FakeProfiles();
    await _pumpUsername(tester, profiles);

    await _submit(tester, '  sanmith_99  ');

    expect(profiles.saves, [('uid-1', 'sanmith_99')]);
    // Saving flips usernameProvider; the gate routes — screen stays put.
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('save failure shows a friendly error, no raw exception', (
    tester,
  ) async {
    final profiles = _FakeProfiles()..throwOnSave = true;
    await _pumpUsername(tester, profiles);

    await _submit(tester, 'sanmith');

    expect(
      find.text("Couldn't save your username. Please try again."),
      findsOneWidget,
    );
    expect(find.textContaining('Exception'), findsNothing);
  });
}
