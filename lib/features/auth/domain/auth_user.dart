/// The signed-in user as everything above `data/` sees them.
///
/// Exists so no presentation-layer file imports `firebase_auth` (T-102,
/// acceptance criterion 4). Four fields, which is exactly what the app
/// reads today: [uid] for Firestore paths and the debug home screen, and
/// the other three for the `/users/{uid}` document UserProfileRepository
/// writes on first sign-in.
///
/// Not a profile model. `/users/{uid}` is the profile; this is the
/// identity Firebase Auth hands back, and it deliberately carries no
/// `createdAt` or `defaultBikeId`.
class AuthUser {
  const AuthUser({
    required this.uid,
    this.displayName,
    this.phoneNumber,
    this.email,
    this.isEmailPasswordUser = false,
  });

  final String uid;

  /// Null whenever the sign-in method didn't supply it: an
  /// email/password account has no [phoneNumber], a phone account has no
  /// [email]. Only [uid] is guaranteed.
  final String? displayName;
  final String? phoneNumber;
  final String? email;

  /// True when the Firebase user authenticated with the email/password
  /// provider. Email-verification gating applies only to this path —
  /// Google and other federated users are never gated. Defaults to false
  /// so existing constructions keep their meaning.
  final bool isEmailPasswordUser;

  /// Value equality is load-bearing here, not decoration. A fresh
  /// instance is allocated for every auth event, and Riverpod compares
  /// with `==` to decide whether dependents rebuild — without this,
  /// maintenance_providers would tear down and re-subscribe its
  /// Firestore listeners on any repeat emission of the same user.
  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.phoneNumber == phoneNumber &&
      other.email == email &&
      other.isEmailPasswordUser == isEmailPasswordUser;

  @override
  int get hashCode =>
      Object.hash(uid, displayName, phoneNumber, email, isEmailPasswordUser);
}
