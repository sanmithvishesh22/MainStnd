// T-102 -- Firestore initialisation.
//
// Lives beside timestamps.dart because both are Firestore adapter code and one
// concern does not want two folders. Architecture.md names no subfolder for
// this -- Section 9 requires only that core/ get named subfolders with nothing
// loose at its root, and that Firebase imports stay inside data/ repositories
// and core/. A file rather than a line in main() so the reason the cache is off
// lives next to the call that turns it off.

import 'package:cloud_firestore/cloud_firestore.dart';

/// Turns Firestore's own offline cache off.
///
/// It is ON by default on Android and iOS, so this is an active disable rather
/// than a declined opt-in -- which is also why T-102 asks for it to be
/// verifiable in the initialisation code.
///
/// Three canonical documents require it, for the same two reasons:
/// Architecture.md Section 4, Rules.md Section 3, and Phase 1's own checklist.
/// Drift is the source of truth, so Firestore's cache would hold a second copy
/// of the same rows with its own independent eviction, and two caches that
/// evict independently is a debugging trap. And losing Firestore's automatic
/// write queue is the point, not a cost: owning the queue is the only way to
/// make a rejected write visible instead of silently vanishing.
///
/// Reference data still reads offline after this, because core/sync caches it
/// deliberately in the local database rather than relying on Firestore doing
/// it incidentally. Owner-tier reads still on Firestore -- the bike summary
/// stream and service records -- do NOT read offline after this, until Phase 2
/// moves them to the local database too. That is accepted rather than
/// overlooked; it is the tradeoff all three documents are describing.
///
/// Must run after Firebase.initializeApp and before anything touches
/// Firestore, which is why main() calls it directly instead of a provider
/// doing it lazily on first read.
void configureFirestore() {
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
}
