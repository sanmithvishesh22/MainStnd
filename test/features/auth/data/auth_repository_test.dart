// AuthRepository.getIdToken tests (T-301 Slice 1, D301-B1).
//
// Hand-written fakes (project convention: no mocking package). FirebaseAuth
// and User are faked via `Fake ... implements`, overriding only the members
// this repository reads; anything else throws UnimplementedError.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';

class _FakeUser extends Fake implements User {
  _FakeUser({this.token, this.throws = false});

  final String? token;
  final bool throws;
  final List<bool> refreshFlags = [];

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    refreshFlags.add(forceRefresh);
    if (throws) throw FirebaseAuthException(code: 'network-request-failed');
    return token;
  }
}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  _FakeFirebaseAuth(this.user);

  final User? user;

  @override
  User? get currentUser => user;
}

void main() {
  test('signed-in user returns token', () async {
    final repo = AuthRepository(
      firebaseAuth: _FakeFirebaseAuth(_FakeUser(token: 'tok-123')),
    );
    expect(await repo.getIdToken(), 'tok-123');
  });

  test('signed-out user returns null', () async {
    final repo = AuthRepository(firebaseAuth: _FakeFirebaseAuth(null));
    expect(await repo.getIdToken(), isNull);
  });

  test('forceRefresh is propagated to the SDK', () async {
    final user = _FakeUser(token: 'tok-123');
    final repo = AuthRepository(firebaseAuth: _FakeFirebaseAuth(user));
    await repo.getIdToken(forceRefresh: true);
    expect(user.refreshFlags, [true]);
  });

  test('SDK failure propagates (caller maps to retryable)', () async {
    final repo = AuthRepository(
      firebaseAuth: _FakeFirebaseAuth(_FakeUser(throws: true)),
    );
    await expectLater(repo.getIdToken(), throwsA(isA<FirebaseAuthException>()));
  });
}
