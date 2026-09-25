/// Represents a user-facing authentication failure, decoupled from
/// Firebase's raw error codes so UI code (your teammate's side)
/// doesn't need to know about FirebaseAuthException internals — it
/// just reads `.message` and shows it.
class AuthFailure implements Exception {
  const AuthFailure({required this.code, required this.message});

  final String code;
  final String message;

  factory AuthFailure.fromFirebaseCode(String code) {
    switch (code) {
      case 'invalid-phone-number':
        return const AuthFailure(
          code: 'invalid-phone-number',
          message:
              "That phone number doesn't look valid. Double-check the country code.",
        );
      case 'invalid-verification-code':
        return const AuthFailure(
          code: 'invalid-verification-code',
          message: 'That code is incorrect. Check the SMS and try again.',
        );
      case 'session-expired':
        return const AuthFailure(
          code: 'session-expired',
          message: 'This code has expired. Request a new one.',
        );
      case 'too-many-requests':
        return const AuthFailure(
          code: 'too-many-requests',
          message: 'Too many attempts. Please try again later.',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return const AuthFailure(
          code: 'invalid-credential',
          message: 'Incorrect email or password.',
        );
      case 'email-already-in-use':
        return const AuthFailure(
          code: 'email-already-in-use',
          message: 'An account already exists with this email.',
        );
      case 'weak-password':
        return const AuthFailure(
          code: 'weak-password',
          message: 'Choose a stronger password (at least 6 characters).',
        );
      case 'operation-not-allowed':
        return const AuthFailure(
          code: 'operation-not-allowed',
          message:
              'Email/password sign-in is currently unavailable. '
              'Please try again later.',
        );
      case 'invalid-email':
        return const AuthFailure(
          code: 'invalid-email',
          message: "That email address doesn't look valid.",
        );
      case 'network-request-failed':
        return const AuthFailure(
          code: 'network-request-failed',
          message: 'Network error. Check your connection and try again.',
        );
      case 'user-disabled':
        return const AuthFailure(
          code: 'user-disabled',
          message: 'This account has been disabled.',
        );
      case 'account-exists-with-different-credential':
        return const AuthFailure(
          code: 'account-exists-with-different-credential',
          message:
              'An account already exists with this email using a different sign-in method.',
        );
      default:
        return AuthFailure(
          code: code,
          message: 'Something went wrong ($code). Please try again.',
        );
    }
  }

  @override
  String toString() => 'AuthFailure($code): $message';
}
