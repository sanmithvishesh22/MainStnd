// The real Bike model and its Firestore repository, replacing BikeSummary.
//
// BikeSummary was an explicit temporary placeholder (its own doc comment said
// "delete when Part 1 defines the real Bike model"). This is that model.
// Bike carries every field firestore.rules allows on a bike document, with the
// two that Add Bike does not initially write (purchaseDate, photoUrl) nullable.
//
// Like BikeSummaryRepository before it, this file keeps all Firestore access
// out of providers and screens (T-102, acceptance criterion 4).

import 'package:cloud_firestore/cloud_firestore.dart';

import '../firestore/timestamps.dart';

/// Lifecycle state of a bike (T-304 D6).
///
/// The enum value names are the canonical Firestore representation
/// (`BikeStatus.sold.name == 'sold'`), so there is no mapping table to
/// drift from the rules allowlist. `status` is lifecycle state only --
/// the UI-selected bike remains `defaultBikeId` on the user profile.
enum BikeStatus { active, sold }

/// A `users/{userId}/bikes/{bikeId}` Firestore document.
class Bike {
  const Bike({
    required this.bikeId,
    required this.vehicleId,
    required this.currentOdometer,
    this.initialOdometer,
    this.registrationNumber,
    this.createdAt,
    this.purchaseDate,
    this.photoUrl,
    this.status = BikeStatus.active,
  });

  final String bikeId;

  /// The resolved vehicle catalog id from T-104. Immutable after creation
  /// (enforced by firestore.rules).
  final String vehicleId;

  /// Odometer reading in km at time of creation (or latest update).
  final int currentOdometer;

  /// Odometer reading in km captured when the bike was added. Immutable
  /// after creation (enforced by firestore.rules): later
  /// [currentOdometer] updates never touch it. Null on bikes created
  /// before this field existed — those keep the legacy 0-km fallback in
  /// reminder arithmetic. With no qualifying service history the
  /// reminder engine uses this as the baseline for trigger selection
  /// (T-307 D8): configured triggers at or behind it are skipped and the
  /// first trigger strictly ahead is evaluated at its own position —
  /// the schedule is never shifted relative to the baseline.
  final int? initialOdometer;

  /// Registration plate number, e.g. "KA02LN1123".
  final String? registrationNumber;

  /// Server timestamp set on creation. Null only during the brief
  /// optimistic-write window (which this app does not have, because
  /// Firestore persistence is disabled -- see firestore_config.dart).
  final DateTime? createdAt;

  /// Not collected during Add Bike (D18). Nullable because it is absent
  /// on every bike created through that flow.
  final DateTime? purchaseDate;

  /// Not collected during Add Bike (D18).
  final String? photoUrl;

  /// Lifecycle state (T-304 D6). Non-nullable in the model: documents
  /// written before `status` existed read back as [BikeStatus.active].
  final BikeStatus status;

  factory Bike.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Bike.fromFirestore called on a non-existent document');
    }
    final rawStatus = data['status'] as String?;
    final BikeStatus status;
    if (rawStatus == null) {
      // Pre-T-304-Slice-4 documents carry no status; they were fully
      // usable bikes, so they read as active rather than failing.
      status = BikeStatus.active;
    } else if (rawStatus == BikeStatus.sold.name) {
      status = BikeStatus.sold;
    } else if (rawStatus == BikeStatus.active.name) {
      status = BikeStatus.active;
    } else {
      throw StateError('Bike.fromFirestore: unknown status "$rawStatus"');
    }
    return Bike(
      bikeId: doc.id,
      vehicleId: data['vehicleId'] as String,
      currentOdometer: (data['currentOdometer'] as num).toInt(),
      initialOdometer: (data['initialOdometer'] as num?)?.toInt(),
      registrationNumber: data['registrationNumber'] as String?,
      createdAt: asDateTime(data['createdAt']),
      purchaseDate: asDateTime(data['purchaseDate']),
      photoUrl: data['photoUrl'] as String?,
      status: status,
    );
  }
}

/// Bikes eligible for active selection (T-304 D7).
///
/// The single source of truth for "which bikes may be the active bike".
/// The main menu and the sold-bike resolution dialog must both use this,
/// so a sold bike can never reappear as an active choice no matter how
/// it was sold or how stale a cached list is. Sold bikes stay in
/// Firestore and in history; they are only excluded from selection.
List<Bike> availableBikes(List<Bike> bikes) =>
    bikes.where((b) => b.status == BikeStatus.active).toList();

/// Whether the sold-bike resolution flow must block (T-304 D7/D8).
///
/// True when a default is set but names no active bike (sold or gone),
/// or when bikes exist but none is active (all sold). False when there
/// are no bikes at all (`_NoBikesHome` owns that case) and when the
/// default is null but an active bike exists (D2 fallback applies).
bool defaultNeedsResolution({
  required List<Bike> bikes,
  required String? defaultBikeId,
}) {
  if (bikes.isEmpty) return false;
  final active = availableBikes(bikes);
  if (active.isEmpty) return true;
  if (defaultBikeId == null) return false;
  return !active.any((b) => b.bikeId == defaultBikeId);
}

/// The bike the active scope resolves to, or null when no active bike
/// exists (T-304 D7/D8: the resolution flow owns that state).
///
/// The current default when it names an active bike, else the first
/// active bike (D2 fallback, restricted to unsold bikes). Never a sold
/// bike.
String? effectiveActiveBikeId({
  required List<Bike> bikes,
  required String? defaultBikeId,
}) {
  final active = availableBikes(bikes);
  if (active.isEmpty) return null;
  if (defaultBikeId != null && active.any((b) => b.bikeId == defaultBikeId)) {
    return defaultBikeId;
  }
  return active.first.bikeId;
}

/// Whether a fill-up odometer reading should replace a bike's persisted
/// odometer.
///
/// True only when the reading is strictly greater: equal readings leave the
/// stored value untouched (no useless write) and lower readings never roll
/// the odometer backwards (a reset/replacement starts a new fill-up series
/// via [FillUp.odometerWasReset], it does not rewind the bike).
bool shouldSyncOdometer({
  required int currentOdometer,
  required int fillUpOdometerKm,
}) {
  return fillUpOdometerKm > currentOdometer;
}

/// Reads and writes `users/{userId}/bikes/`.
class BikeRepository {
  BikeRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(String uid) {
    return _firestore.collection('users').doc(uid).collection('bikes');
  }

  /// Creates a bike document with a Firestore-generated bikeId and returns
  /// the generated id.
  ///
  /// Uses `collection.doc()` for id generation then `ref.set()` -- never
  /// `.add()` -- so the bikeId is known before the write and can be used
  /// for the defaultBikeId update that follows.
  ///
  /// The creation-time odometer is written twice: as `currentOdometer`
  /// (which later fill-ups advance monotonically) and as
  /// `initialOdometer` (which never changes again and anchors the
  /// service schedule when no service history exists yet).
  Future<String> create({
    required String uid,
    required String vehicleId,
    required int currentOdometer,
    required String registrationNumber,
  }) async {
    final ref = _collection(uid).doc();
    await ref.set({
      'vehicleId': vehicleId,
      'currentOdometer': currentOdometer,
      'initialOdometer': currentOdometer,
      'registrationNumber': registrationNumber,
      'createdAt': FieldValue.serverTimestamp(),
      // New bikes are always active (T-304 D6).
      'status': BikeStatus.active.name,
    });
    return ref.id;
  }

  /// Marks a bike sold (T-304 D6–D9).
  ///
  /// Updates only the `status` field. No fill-up, service record, ride, or
  /// other historical document is touched (D10: no cascade). Ownership is
  /// enforced by `firestore.rules` (owner-only update). Idempotent:
  /// marking an already-sold bike sold is a no-op write with no side
  /// effects. Direct Firestore write, online-only -- D3 keeps offline
  /// bike operations out of scope.
  Future<void> markSold({required String uid, required String bikeId}) {
    return _collection(
      uid,
    ).doc(bikeId).update({'status': BikeStatus.sold.name});
  }

  /// Synchronizes the bike's odometer from a newly saved fill-up reading.
  ///
  /// Reads the bike document, compares its persisted `currentOdometer`
  /// against [odometerKm] with [shouldSyncOdometer], and issues a
  /// field-only `currentOdometer` update only when the reading is newer.
  /// Equal or lower readings are a no-op: the odometer never rolls
  /// backwards (resets start a new fill-up series, they do not rewind the
  /// bike). A missing bike document or a missing stored reading is also a
  /// no-op — the fill-up itself is already saved by the time this runs.
  ///
  /// Only this bike's document is touched. Ownership and monotonicity are
  /// additionally enforced by `firestore.rules` (owner-only update,
  /// `currentOdometer` never decreases). Direct Firestore write,
  /// online-only, like [markSold]/[updatePurchaseDate]: no queue entry is
  /// produced — the next stream emission carries the new reading to every
  /// watcher.
  Future<void> updateCurrentOdometer({
    required String uid,
    required String bikeId,
    required int odometerKm,
  }) async {
    final ref = _collection(uid).doc(bikeId);
    final data = (await ref.get()).data();
    if (data == null) return;
    final current = (data['currentOdometer'] as num?)?.toInt();
    if (current == null) return;
    if (!shouldSyncOdometer(
      currentOdometer: current,
      fillUpOdometerKm: odometerKm,
    )) {
      return;
    }
    await ref.update({'currentOdometer': odometerKm});
  }

  /// Sets or clears the bike's purchase date (T-314).
  ///
  /// Updates only the `purchaseDate` field — never rewrites the document.
  /// A null date records an explicit "I don't know". Ownership is
  /// enforced by `firestore.rules` (owner-only update; the merged
  /// document still satisfies every update constraint because nothing
  /// else changes). Direct Firestore write, online-only, like [markSold]:
  /// no queue entry is produced — the next stream emission carries the
  /// new date to every watcher.
  Future<void> updatePurchaseDate({
    required String uid,
    required String bikeId,
    required DateTime? purchaseDate,
  }) {
    return _collection(uid).doc(bikeId).update({'purchaseDate': purchaseDate});
  }

  /// All bikes for a user. The stream fires on any change to the collection.
  Stream<List<Bike>> watchAll(String uid) {
    return _collection(uid).snapshots().map(
      (snapshot) => snapshot.docs.map(Bike.fromFirestore).toList(),
    );
  }

  /// Server-confirmed bike discovery for restore (T-302 Slice 5 fix).
  ///
  /// Reads `users/{uid}/bikes` straight from the server, bypassing the
  /// listener path: with Firestore persistence disabled an offline
  /// `snapshots()` listener can emit an immediate `[]` that is NOT server
  /// state, and the restore must never read that as "no bikes".
  /// `Source.server` generates an error when the server cannot be reached
  /// (never a silent offline `[]`), so `[]` here means genuinely-no-bikes
  /// and unavailability surfaces as a throw. Read-only and unstored: the
  /// result is returned, never persisted (T-302 D1).
  Future<List<Bike>> fetchBikesFromServer(String uid) async {
    final snapshot = await _collection(
      uid,
    ).get(const GetOptions(source: Source.server));
    return snapshot.docs.map(Bike.fromFirestore).toList();
  }

  /// A single bike document.
  Stream<Bike> watch({required String uid, required String bikeId}) {
    return _collection(uid).doc(bikeId).snapshots().map(Bike.fromFirestore);
  }
}
