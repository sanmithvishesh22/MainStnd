import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth_failure.dart';

/// Wraps FirebaseAuth + Google Sign-In behind a single interface.
///
/// This should be the only place in the app that imports
/// `firebase_auth` or `google_sign_in` directly — everything else
/// (including UI) should depend on this repository via the Riverpod
/// providers in `auth_providers.dart`.
///
/// Per mainstnd-auth-requirements.md:
/// - Login methods: Phone (OTP), Google, Email/Password
/// - Sign in with Apple is deferred — NOT implemented here — until
///   Apple Developer Program enrollment is active
/// - `/users/{uid}` profile creation is NOT this repository's job —
///   see user_profile_repository.dart
class AuthRepository {
  AuthRepository({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
  })  : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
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
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<void> signOut() async {
    await Future.wait([
      _firebaseAuth.signOut(),
      _googleSignIn.signOut(),
    ]);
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
          final userCredential = await _firebaseAuth.signInWithCredential(credential);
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
      final GoogleSignInAccount googleUser =
          await _googleSignIn.authenticate(scopeHint: ['email']);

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
}
