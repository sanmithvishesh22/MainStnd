import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth_failure.dart';
import '../domain/auth_user.dart';

/// Wraps FirebaseAuth + Google Sign-In behind a single interface.
///
/// This is the only place in `lib/` that imports `firebase_auth` or
/// `google_sign_in` — everything else, UI included, depends on this
/// repository through the Riverpod providers in `auth_providers.dart`.
/// That was aspirational when first written and is now enforced: the auth
/// state exposed below is [AuthUser], a plain domain type, so no
/// presentation-layer file needs the Firebase package even to name it
/// (T-102, acceptance criterion 4).
///
/// Per mainstnd-auth-requirements.md:
/// - Login methods: Phone (OTP), Google, Email/Password
/// - Sign in with Apple is deferred — NOT implemented here — until
///   Apple Developer Program enrollment is active
/// - `/users/{uid}` profile creation is NOT this repository's job —
///   see user_profile_repository.dart
class AuthRepository {
  AuthRepository({FirebaseAuth? firebaseAuth, GoogleSignIn? googleSignIn})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
      _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;

  bool _googleSignInInitialized = false;

  /// Must be called once during app startup, before any call to
  /// [signInWithGoogle]. Safe to call more than once — only runs the
  /// underlying initialization the first time.
  ///
  /// google_sign_in v7+ requires this explicit initialize() step —
  /// earlier versions of the package did this implicitly. See
  /// integration notes in this kit's README for exactly where to call
  /// this from main().
  ///
  /// [iosClientId] is usually not needed if your
  /// GoogleService-Info.plist has a REVERSED_CLIENT_ID entry, but pass
  /// it explicitly if Google sign-in fails to launch on iOS.
  Future<void> initialize({String? iosClientId, String? serverClientId}) async {
    if (_googleSignInInitialized) return;
    await _googleSignIn.initialize(
      clientId: iosClientId,
      serverClientId: serverClientId,
    );
    _googleSignInInitialized = true;
  }

  // ---------------------------------------------------------------
  // Auth state
  // ---------------------------------------------------------------

  /// Emits the current user whenever sign-in state changes, including
  /// once at app startup if a session was already persisted from a
  /// previous launch (Firebase Auth persistence is on by default).
  Stream<AuthUser?> get authStateChanges =>
      _firebaseAuth.authStateChanges().map(_toAuthUser);

  AuthUser? get currentUser => _toAuthUser(_firebaseAuth.currentUser);

  /// Current Firebase ID token for backend-authenticated calls (T-301 D301-B1).
  ///
  /// Returns null when signed out. Throws when a signed-in session cannot
  /// produce a token (network/refresh failure) so callers can distinguish
  /// "no session" (null, terminal) from "transient" (throw, retryable).
  /// Never stored, never logged: Firebase SDK owns caching/refresh.
  Future<String?> getIdToken({bool forceRefresh = false}) {
    final user = _firebaseAuth.currentUser;
    if (user == null) return Future.value();
    return user.getIdToken(forceRefresh);
  }

  /// Firebase's `User` is mutable and the same instance is reused across
  /// emissions; [AuthUser] is an immutable snapshot of the four fields
  /// the app actually reads. Private on purpose — it is what stops
  /// `User` escaping this class.
  static AuthUser? _toAuthUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      displayName: user.displayName,
      phoneNumber: user.phoneNumber,
      email: user.email,
      isEmailPasswordUser:
          user.providerData.any((info) => info.providerId == 'password'),
    );
  }

  /// Re-reads the Firebase user and reports the current server-side
  /// email-verified flag. Used after the rider opens Firebase's
  /// verification link, when `emailVerified` may have flipped but
  /// `authStateChanges` has not re-emitted (reload alone does not emit).
  /// Returns false when signed out. Throws [AuthFailure] on SDK failure.
  Future<bool> refreshEmailVerified() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
    return _firebaseAuth.currentUser?.emailVerified ?? false;
  }

  Future<void> signOut() async {
    await Future.wait([_firebaseAuth.signOut(), _googleSignIn.signOut()]);
  }

  // ---------------------------------------------------------------
  // Phone (OTP)
  // ---------------------------------------------------------------

  /// Starts phone verification. Exactly one of [onCodeSent] or
  /// [onAutoVerified] fires once Firebase responds.
  ///
  /// [onAutoVerified] matters: on Android, Firebase can auto-detect
  /// the SMS and sign the user in without them ever typing a code —
  /// UI must handle this path, not just assume codeSent always fires.
  Future<void> sendPhoneOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(UserCredential credential) onAutoVerified,
    required void Function(AuthFailure failure) onFailed,
    int? forceResendingToken,
  }) async {
    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          final userCredential = await _firebaseAuth.signInWithCredential(
            credential,
          );
          onAutoVerified(userCredential);
        } on FirebaseAuthException catch (e) {
          onFailed(AuthFailure.fromFirebaseCode(e.code));
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        onFailed(AuthFailure.fromFirebaseCode(e.code));
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        // No-op: verificationId was already delivered via codeSent.
        // This just means Android's SMS auto-retrieval window closed —
        // the user can still type the code in manually.
      },
    );
  }

  /// Completes phone sign-in using the code the user typed in.
  /// Throws [AuthFailure] on invalid/expired codes.
  Future<UserCredential> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      return await _firebaseAuth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
  }

  // ---------------------------------------------------------------
  // Google
  // ---------------------------------------------------------------

  /// Returns null if the user cancels the Google account picker.
  /// Throws [AuthFailure] on any other failure.
  ///
  /// Uses the google_sign_in v7+ API (authenticate() + a separate
  /// authorization step for scopes) — this package's API changed
  /// significantly in v7. If the package gets upgraded further,
  /// re-check https://pub.dev/packages/google_sign_in before assuming
  /// this still matches.
  Future<UserCredential?> signInWithGoogle() async {
    if (!_googleSignInInitialized) {
      throw StateError(
        'AuthRepository.initialize() must be called before signInWithGoogle(). '
        'See the README for where to call this in main().',
      );
    }
    try {
      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate(
        scopeHint: ['email'],
      );

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );
      return await _firebaseAuth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw AuthFailure(
        code: e.code.toString(),
        message: 'Google sign-in failed. Please try again.',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
  }

  // ---------------------------------------------------------------
  // Email / Password
  // ---------------------------------------------------------------

  /// Throws [AuthFailure] on failure (e.g. email already in use, weak
  /// password).
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
  }

  /// Throws [AuthFailure] on failure (e.g. wrong password, no such
  /// account).
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
  }

  /// Sends Firebase's built-in verification email to the currently
  /// signed-in user. Firebase handles the link and the verification
  /// page — the app just needs to tell the rider to check their inbox,
  /// then reload the user to observe `emailVerified`. Throws
  /// [AuthFailure] when there is no signed-in user or Firebase rejects
  /// the request.
  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw const AuthFailure(
        code: 'verification-no-user',
        message: 'You need to be signed in to verify your email.',
      );
    }
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
  }
  /// Sends a password-reset email. Firebase handles the link and the
  /// reset page — the app just needs to tell the rider to check their
  /// inbox. Throws [AuthFailure] on an invalid or unknown email.
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromFirebaseCode(e.code);
    }
  }
}
