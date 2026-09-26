import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/auth_user.dart';

/// Creates a Firestore `/users/{uid}` profile document for a signed-in
/// user if one doesn't already exist. Safe to call on every sign-in
/// and every app startup — a no-op if the profile is already there.
///
/// Per mainstnd-auth-requirements.md: this runs client-side, not via
/// a Cloud Function (the project stays on Firebase's free Spark plan
/// — see that doc for why). `firestore.rules` already permits this;
/// no rules change was needed for this design.
///
/// Uses a transaction rather than a plain get-then-set to close a
/// narrow but real race: two near-simultaneous calls could both see
/// "doesn't exist" and each write, with the second silently
/// overwriting the first's createdAt (and anything else on the
/// profile by that point).
class UserProfileRepository {
  UserProfileRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Fields set on creation match the schema in
  /// data-handoff/MainStnd_Firestore_Schema_v1.1.docx. This intentionally does NOT
  /// update an existing profile's fields if the underlying Firebase
  /// Auth user changes later (e.g. display name updated) — account
  /// linking and profile-sync-on-change are both out of v1 scope, see
  /// the auth requirements doc's "Explicitly deferred" section.
  Future<void> ensureUserProfileExists(AuthUser user) async {
    final docRef = _firestore.collection('users').doc(user.uid);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (snapshot.exists) return;

      transaction.set(docRef, {
        'displayName': user.displayName,
        'phoneNumber': user.phoneNumber,
        'email': user.email,
        // MainStnd username (chosen by the rider after first Google
        // sign-in, not the Google display name). Null until chosen.
        'username': null,
        'createdAt': FieldValue.serverTimestamp(),
        'defaultBikeId': null,
      });
    });
  }

  /// Streams the defaultBikeId field from the user profile. Returns null when
  /// the profile does not exist yet or the field is absent/null.
  Stream<String?> watchDefaultBikeId(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data();
      if (data == null) return null;
      return data['defaultBikeId'] as String?;
    });
  }

  /// Streams the MainStnd username field from the user profile. Null when
  /// the profile does not exist yet, the field is absent/null (username
  /// not chosen yet), or it is an empty string.
  Stream<String?> watchUsername(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final data = doc.data();
      if (data == null) return null;
      final username = data['username'] as String?;
      if (username == null || username.isEmpty) return null;
      return username;
    });
  }

  /// Saves the rider-chosen MainStnd username. This is an application
  /// profile field keyed by Firebase UID — never an auth credential, and
  /// never used to look up an account. Owner-only write, already permitted
  /// by firestore.rules; no rules change needed.
  ///
  /// Uses create-or-merge set (not update): email/password signup calls
  /// this immediately after account creation, before the bootstrap
  /// provider's transaction has necessarily created the profile document.
  /// Merge preserves every existing field; only `username` is written.
  Future<void> setUsername({required String uid, required String username}) {
    return _firestore.collection('users').doc(uid).set({
      'username': username,
    }, SetOptions(merge: true));
  }

  /// Sets the user's default bike. Called from the composition root after a
  /// new bike is created -- maintenance never imports this file directly.
  Future<void> updateDefaultBikeId(String uid, String bikeId) async {
    await _firestore.collection('users').doc(uid).update({
      'defaultBikeId': bikeId,
    });
  }
}
