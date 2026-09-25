// AuthRepository.signInWithGoogle tests.
//
// Hand-written fakes (project convention: no mocking package). GoogleSignIn,
// GoogleSignInAccount and FirebaseAuth are faked via `Fake ... implements`,
// overriding only the members the repository reads.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mainstnd/features/auth/data/auth_repository.dart';
import 'package:mainstnd/features/auth/domain/auth_failure.dart';

class _FakeGoogleAuth extends Fake implements GoogleSignInAuthentication {
  @override
  String? get idToken => 'google-id-token';
}

class _FakeGoogleAccount extends Fake implements GoogleSignInAccount {
  @override
  GoogleSignInAuthentication get authentication => _FakeGoogleAuth();
}

class _FakeGoogleSignIn extends Fake implements GoogleSignIn {
  _FakeGoogleSignIn({this.account, this.error});

  final GoogleSignInAccount? account;
  final Object? error;

  @override
  Future<void> initialize({
    String? clientId,
    String? serverClientId,
    String? nonce,
    String? hostedDomain,
  }) async {}

  @override
  Future<GoogleSignInAccount> authenticate({
    List<String> scopeHint = const <String>[],
  }) async {
    if (error != null) throw error!;
    return account!;
  }
}

class _FakeUserCredential extends Fake implements UserCredential {}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  AuthCredential? seenCredential;

  AuthCredential? Function(AuthCredential)? onSignIn;
  Object? signInError;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    seenCredential = credential;
    if (signInError != null) throw signInError!;
    if (onSignIn != null) return onSignIn!(credential)! as UserCredential;
    return _FakeUserCredential();
  }
}

AuthRepository _repo({
  GoogleSignInAccount? account,
  Object? error,
  Object? signInError,
}) {
  final fakeAuth = _FakeFirebaseAuth()..signInError = signInError;
  final repo = AuthRepository(
    firebaseAuth: fakeAuth,
    googleSignIn: _FakeGoogleSignIn(account: account, error: error),
  );
  return repo;
}

void main() {
  test(
    'Google success authenticates Firebase with the Google credential',
    () async {
      final fakeAuth = _FakeFirebaseAuth();
      final repo = AuthRepository(
        firebaseAuth: fakeAuth,
        googleSignIn: _FakeGoogleSignIn(account: _FakeGoogleAccount()),
      );
      await repo.initialize();

      final result = await repo.signInWithGoogle();

      expect(result, isNotNull);
      expect(fakeAuth.seenCredential, isNotNull);
      expect(fakeAuth.seenCredential!.providerId, 'google.com');
    },
  );

  test('Google cancellation returns null (not a failure)', () async {
    final repo = _repo(
      error: const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      ),
    );
    await repo.initialize();

    expect(await repo.signInWithGoogle(), isNull);
  });

  test('other Google errors become AuthFailure', () async {
    final repo = _repo(
      error: const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
        description: 'nope',
      ),
    );
    await repo.initialize();

    await expectLater(repo.signInWithGoogle(), throwsA(isA<AuthFailure>()));
  });

  test('Firebase credential rejection becomes AuthFailure', () async {
    final repo = _repo(
      account: _FakeGoogleAccount(),
      signInError: FirebaseAuthException(
        code: 'account-exists-with-different-credential',
      ),
    );
    await repo.initialize();

    Object? err;
    try {
      await repo.signInWithGoogle();
    } catch (e) {
      err = e;
    }
    expect(err, isA<AuthFailure>());
    expect((err as AuthFailure).message, contains('different sign-in method'));
  });

  test('signInWithGoogle requires initialize() first', () async {
    final repo = AuthRepository(
      firebaseAuth: _FakeFirebaseAuth(),
      googleSignIn: _FakeGoogleSignIn(account: _FakeGoogleAccount()),
    );

    await expectLater(repo.signInWithGoogle(), throwsStateError);
  });
}
