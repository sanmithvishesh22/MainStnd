// AuthRepository.getIdToken tests (T-301 Slice 1, D301-B1).
//
// Hand-written fakes (project convention: no mocking package). FirebaseAuth
// and User are faked via `Fake ... implements`, overriding only the members
// this repository reads; anything else throws UnimplementedError.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_failure.dart';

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

class _FakeVerifiableUser extends Fake implements User {
  _FakeVerifiableUser({this.throws = false});

  final bool throws;
  int verificationSends = 0;

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? _]) async {
    if (throws) throw FirebaseAuthException(code: 'too-many-requests');
    verificationSends++;
  }
}

class _FakeReloadableUser extends Fake implements User {
  _FakeReloadableUser({this.verified = false, this.throws = false});

  final bool verified;
  final bool throws;
  int reloads = 0;

  @override
  Future<void> reload() async {
    reloads++;
    if (throws) throw FirebaseAuthException(code: 'network-request-failed');
  }

  @override
  bool get emailVerified => verified;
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

  test('refreshEmailVerified reloads and reports the fresh flag', () async {
    final user = _FakeReloadableUser(verified: true);
    final repo = AuthRepository(firebaseAuth: _FakeFirebaseAuth(user));

    expect(await repo.refreshEmailVerified(), isTrue);
    expect(user.reloads, 1);
  });

  test('refreshEmailVerified false when unverified', () async {
    final repo = AuthRepository(
      firebaseAuth: _FakeFirebaseAuth(_FakeReloadableUser(verified: false)),
    );

    expect(await repo.refreshEmailVerified(), isFalse);
  });

  test('refreshEmailVerified false when signed out', () async {
    final repo = AuthRepository(firebaseAuth: _FakeFirebaseAuth(null));

    expect(await repo.refreshEmailVerified(), isFalse);
  });

  test('refreshEmailVerified maps SDK failure to AuthFailure', () async {
    final repo = AuthRepository(
      firebaseAuth: _FakeFirebaseAuth(_FakeReloadableUser(throws: true)),
    );

    await expectLater(
      repo.refreshEmailVerified(),
      throwsA(isA<AuthFailure>()),
    );
  });

  test('sendEmailVerification delegates to the signed-in user', () async {
    final user = _FakeVerifiableUser();
    final repo = AuthRepository(firebaseAuth: _FakeFirebaseAuth(user));

    await repo.sendEmailVerification();

    expect(user.verificationSends, 1);
  });

  test('sendEmailVerification without a user throws AuthFailure', () async {
    final repo = AuthRepository(firebaseAuth: _FakeFirebaseAuth(null));

    await expectLater(
      repo.sendEmailVerification(),
      throwsA(isA<AuthFailure>()),
    );
  });

  test('sendEmailVerification maps SDK failure to AuthFailure', () async {
    final repo = AuthRepository(
      firebaseAuth: _FakeFirebaseAuth(_FakeVerifiableUser(throws: true)),
    );

    await expectLater(
      repo.sendEmailVerification(),
      throwsA(isA<AuthFailure>()),
    );
  });
}
