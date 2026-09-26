// UserProfileRepository regression tests.
//
// Fakes follow project convention (hand-written, subclass-and-override;
// the ignore comments below are needed because the Firestore client
// seals these platform types, which cannot otherwise be faked).
// Covers the physical-device defect where email/password signup called
// setUsername immediately after account creation, before the bootstrap
// provider had created /users/{uid}: the old update() threw not-found
// on the missing document. setUsername must create-or-merge instead.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/auth/data/user_profile_repository.dart';

// ignore: subtype_of_sealed_class
/// Simulates a /users/{uid} document that does not exist yet: update()
/// throws exactly as cloud_firestore does for a missing document, while
/// set() with merge succeeds and records what was written.
class _FakeDocument extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  final List<Map<String, dynamic>> sets = [];
  final List<SetOptions?> setOptions = [];

  Map<String, dynamic>? get lastSetData => sets.isEmpty ? null : sets.last;
  SetOptions? get lastSetOptions =>
      setOptions.isEmpty ? null : setOptions.last;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    sets.add(Map<String, dynamic>.of(data));
    setOptions.add(options);
  }

  @override
  Future<void> update(Map<Object, Object?> data) {
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'not-found',
      message: 'No document to update',
    );
  }
}

// ignore: subtype_of_sealed_class
class _FakeCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _FakeCollection(this.docRef);

  final _FakeDocument docRef;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => docRef;
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  _FakeFirestore(this.collectionRef);

  final _FakeCollection collectionRef;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      collectionRef;
}

void main() {
  test(
    'setUsername succeeds when the profile document does not exist yet',
    () async {
      final doc = _FakeDocument();
      final repo = UserProfileRepository(
        firestore: _FakeFirestore(_FakeCollection(doc)),
      );

      // Must not throw: update() on this fake always throws not-found.
      await repo.setUsername(uid: 'new-uid-1', username: 'testrider1');

      expect(doc.lastSetData, {'username': 'testrider1'});
    },
  );

  test('setUsername merges so existing profile fields are preserved', () async {
    final doc = _FakeDocument();
    final repo = UserProfileRepository(
      firestore: _FakeFirestore(_FakeCollection(doc)),
    );

    await repo.setUsername(uid: 'uid-1', username: 'testrider1');

    // Only the username field is written; merge keeps everything else.
    expect(doc.lastSetData?.keys, ['username']);
    expect(doc.lastSetOptions?.merge, isTrue);
  });
}
