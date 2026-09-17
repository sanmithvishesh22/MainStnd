import '../../../../core/firestore/timestamps.dart';

/// `users/{userId}/bikes/{bikeId}/fillUps/{fillUpId}` — one refuelling
/// event, optionally captured by OCR of the pump meter and odometer.
///
/// ## The field is `litres`, not `liters`
///
/// The deployed `firestore.rules` validate `request.resource.data.litres`
/// (British spelling — see the `match /fillUps/{fillUpId}` block). A write
/// using `liters` does not store a slightly-wrong field, it is **rejected**:
/// the rule evaluates `litres is number` against an absent field, which is
/// false, so `create`/`update` is denied. The symptom is a
/// permission-denied error while this model looks perfectly correct, so the
/// spelling is called out here deliberately. The whole repo is consistent
/// on `litres` — the rules, `test/firestore_rules.test.js`, and the schema
/// doc — and nothing anywhere uses `liters`. Keep it that way.
///
/// ## Which fields the rules actually enforce
///
/// Only `litres` (number, > 0), `odometerKm` (number, >= 0), and `costInr`
/// (absent, null, or a number >= 0) are validated. There is **no**
/// `hasOnly()` allowlist on this collection — unlike `bikes/{bikeId}` —
/// so the photo and OCR fields below need no rules change to be written
/// (confirmed against the deployed rules file, Aug 2026). Everything else
/// here is therefore unvalidated at the storage layer, which is why
/// [FillUp.fromMap] treats several fields as possibly-missing even
/// though this constructor requires them.
class FillUp {
  const FillUp({
    required this.id,
    this.bikeId,
    required this.timestamp,
    required this.litres,
    required this.odometerKm,
    required this.isFullTank,
    this.odometerWasReset = false,
    this.costInr,
    this.ocrConfidence,
    this.wasManuallyCorrected = false,
    this.correctedFields = const <String>[],
    this.odometerPhotoUrl,
    this.pumpMeterPhotoUrl,
    this.odometerOcrRawText,
    this.pumpMeterOcrRawText,
    this.authoritativeUpdatedAt,
  });

  final String id;

  /// The bike this fill-up belongs to (T-304 Slice 1, T-304 D1).
  ///
  /// Null means *unattributed*: a row written before the local bikeId column
  /// existed. Never fabricated, never defaulted. Deliberately excluded from
  /// [toFirestore] — the bike travels as the document path, not the payload,
  /// so the sync payload is unchanged.
  final String? bikeId;

  /// When the fill-up happened. Not rules-enforced, but load-bearing:
  /// mileage is computed between consecutive fill-ups, so ordering is
  /// what makes the numbers mean anything.
  final DateTime timestamp;

  /// Litres dispensed. Required by firestore.rules and must be > 0.
  ///
  /// Stored as a Firestore number, which means a whole-number fill (say
  /// `5`) comes back as an `int`, not a `double` — hence the
  /// `as num` + `toDouble()` read in [FillUp.fromMap] rather than
  /// a direct `as double` cast, which would throw on exactly that case.
  final double litres;

  /// Odometer reading at the pump. Required by firestore.rules, >= 0.
  final int odometerKm;

  /// Whether the tank was filled to full.
  ///
  /// This is not cosmetic and not optional. Mileage (km/l) can only be
  /// derived full-tank-to-full-tank: a partial fill tells you how much
  /// fuel went in, but not how much was actually burned since the last
  /// stop, because the starting level is unknown. Any km/l trend or
  /// anomaly check must therefore skip or special-case partial fills
  /// rather than treating every consecutive pair as comparable.
  final bool isFullTank;

  /// T-202: whether the rider marked the odometer as reset, rolled over, or
  /// replaced at this fill-up. When true, this fill-up starts a new odometer
  /// series and its reading is not compared against the previous one — the
  /// only signal separating a legitimate reset from a rejected decreasing
  /// reading. Defaults false; not enforced by firestore.rules (no hasOnly
  /// allowlist on this collection, so no rules change is needed to store it).
  final bool odometerWasReset;

  /// Amount paid, in rupees. Optional per firestore.rules (may be
  /// absent or null). Kept as [num] rather than [double] to match
  /// whatever Firestore stored — the same choice ServiceRecord makes
  /// for its own `costInr`.
  final num? costInr;

  /// OCR's self-reported confidence for this capture, 0.0–1.0. Null
  /// when the entry was typed by hand and no OCR ran.
  final double? ocrConfidence;

  /// Whether the user changed any OCR-suggested value before saving.
  final bool wasManuallyCorrected;

  /// *Which* fields the user corrected, e.g. `['odometerKm']` — not
  /// just that some correction happened.
  ///
  /// This exists to make later OCR accuracy tuning data-driven: with
  /// per-field records you can see "odometerKm is corrected 40% of the
  /// time, litres only 5%" and spend the tuning effort where it pays.
  /// A bare bool cannot tell you that. Kept in sync with
  /// [wasManuallyCorrected], which is true exactly when this is
  /// non-empty.
  final List<String> correctedFields;

  /// Storage URLs for the captured photos. Null when the user typed the
  /// entry rather than photographing it.
  final String? odometerPhotoUrl;
  final String? pumpMeterPhotoUrl;

  /// Raw ML Kit output, kept for debugging and for auditing OCR
  /// accuracy against what the user ultimately saved. Not for display.
  final String? odometerOcrRawText;
  final String? pumpMeterOcrRawText;

  /// Backend-authoritative last-write time (T-301 D301-1). Written ONLY
  /// from a BackendSyncWriter response, never from the device clock, and
  /// deliberately excluded from [toFirestore] like [bikeId]. Null until
  /// the first backend push. The pull slice compares this, not [timestamp]
  /// or local row time, for last-write-wins.
  final DateTime? authoritativeUpdatedAt;

  factory FillUp.fromMap(String id, Map<String, dynamic> data) {
    final timestamp = asDateTime(data['timestamp']);
    if (timestamp == null) {
      // Deliberately stricter than ServiceRecord.fromMap, which
      // falls back to DateTime.now() for a missing date. That fallback
      // is reasonable there — a wrong service date only degrades one
      // half of a reminder calculation. Here it would be actively
      // harmful: a fill-up stamped "now" is sorted to the end of the
      // history, so the km/l figures either side of it are computed
      // against the wrong neighbour and the user is shown fabricated
      // mileage. Failing loudly is better than quietly wrong numbers,
      // and the repository layer should map this to a typed failure
      // naming the document.
      throw StateError(
        'FillUp $id has a missing or non-date "timestamp" field; '
        'refusing to guess a date because it would corrupt mileage ordering',
      );
    }

    // firestore.rules do require `litres` and `odometerKm` on every
    // client write — but the Admin SDK and the Firebase console bypass
    // rules completely. `firestore-seed/seed.js` bypasses them by
    // design, and a console-created doc in dev was found spelling this
    // field `liters`, so "the rules guarantee it" is not a safe basis
    // for an unguarded cast. These checks refuse the document for the
    // same reason the timestamp check above does, but they name the
    // document and the field instead of surfacing an opaque
    // "Null is not a subtype of num" error from inside the parse.
    final rawLitres = data['litres'];
    if (rawLitres is! num) {
      throw StateError(
        'FillUp $id has a missing or non-numeric "litres" field '
        '(found ${rawLitres.runtimeType}) — the field is "litres", not '
        '"liters", and an American-spelled document lands here',
      );
    }

    final rawOdometerKm = data['odometerKm'];
    if (rawOdometerKm is! num) {
      throw StateError(
        'FillUp $id has a missing or non-numeric "odometerKm" '
        'field (found ${rawOdometerKm.runtimeType})',
      );
    }

    return FillUp(
      id: id,
      // Firestore documents carry no bikeId field (the bike is the document
      // path), so this reads null for cloud rows — unattributed, not missing.
      bikeId: data['bikeId'] as String?,
      timestamp: timestamp,
      litres: rawLitres.toDouble(),
      odometerKm: rawOdometerKm.toInt(),
      // Defaults to false when absent, which is the fail-safe
      // direction: a record that only *might* be a full tank gets
      // excluded from km/l maths rather than silently producing a
      // wrong figure. Not rules-enforced, so absence is a real
      // possibility for any record written before this field existed.
      isFullTank: data['isFullTank'] as bool? ?? false,
      // Absent on every document written before the backend stamped it;
      // null (not epoch, not now) so pull-side LWW can distinguish
      // "never authoritatively written" from a real timestamp.
      authoritativeUpdatedAt: asDateTime(data['updatedAt']),
      // Defaults false when absent (older rows / non-allowlisted writes).
      odometerWasReset: data['odometerWasReset'] as bool? ?? false,
      costInr: data['costInr'] as num?,
      ocrConfidence: (data['ocrConfidence'] as num?)?.toDouble(),
      wasManuallyCorrected: data['wasManuallyCorrected'] as bool? ?? false,
      correctedFields: (data['correctedFields'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      odometerPhotoUrl: data['odometerPhotoUrl'] as String?,
      pumpMeterPhotoUrl: data['pumpMeterPhotoUrl'] as String?,
      odometerOcrRawText: data['odometerOcrRawText'] as String?,
      pumpMeterOcrRawText: data['pumpMeterOcrRawText'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'timestamp': timestamp,
      'litres': litres,
      'odometerKm': odometerKm,
      'isFullTank': isFullTank,
      'odometerWasReset': odometerWasReset,
      'wasManuallyCorrected': wasManuallyCorrected,
      if (costInr != null) 'costInr': costInr,
      if (ocrConfidence != null) 'ocrConfidence': ocrConfidence,
      if (correctedFields.isNotEmpty) 'correctedFields': correctedFields,
      if (odometerPhotoUrl != null) 'odometerPhotoUrl': odometerPhotoUrl,
      if (pumpMeterPhotoUrl != null) 'pumpMeterPhotoUrl': pumpMeterPhotoUrl,
      if (odometerOcrRawText != null) 'odometerOcrRawText': odometerOcrRawText,
      if (pumpMeterOcrRawText != null)
        'pumpMeterOcrRawText': pumpMeterOcrRawText,
    };
  }

  /// Complete local state as plain JSON-safe values (T-301 Slice 3).
  ///
  /// Unlike [toFirestore], this includes [bikeId] and
  /// [authoritativeUpdatedAt] (ISO-8601 strings, nulls preserved): it is
  /// the preserved-loser record for SyncConflicts, not a sync payload,
  /// so attribution and conflict timestamps must survive the round trip.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bikeId': bikeId,
      'timestamp': timestamp.toIso8601String(),
      'litres': litres,
      'odometerKm': odometerKm,
      'isFullTank': isFullTank,
      'odometerWasReset': odometerWasReset,
      'costInr': costInr,
      'ocrConfidence': ocrConfidence,
      'wasManuallyCorrected': wasManuallyCorrected,
      'correctedFields': List<String>.from(correctedFields),
      'odometerPhotoUrl': odometerPhotoUrl,
      'pumpMeterPhotoUrl': pumpMeterPhotoUrl,
      'odometerOcrRawText': odometerOcrRawText,
      'pumpMeterOcrRawText': pumpMeterOcrRawText,
      'authoritativeUpdatedAt': authoritativeUpdatedAt?.toIso8601String(),
    };
  }

  /// Rupees per litre for this fill-up, or null when [costInr] wasn't
  /// recorded. Cheap derived value, kept here rather than in a
  /// calculator because it needs no other fill-up for context.
  double? get costPerLitre {
    final cost = costInr;
    if (cost == null || litres <= 0) return null;
    return cost.toDouble() / litres;
  }

  FillUp copyWith({
    String? bikeId,
    DateTime? timestamp,
    double? litres,
    int? odometerKm,
    bool? isFullTank,
    bool? odometerWasReset,
    num? costInr,
    double? ocrConfidence,
    bool? wasManuallyCorrected,
    List<String>? correctedFields,
    String? odometerPhotoUrl,
    String? pumpMeterPhotoUrl,
    String? odometerOcrRawText,
    String? pumpMeterOcrRawText,
    DateTime? authoritativeUpdatedAt,
  }) {
    return FillUp(
      id: id,
      bikeId: bikeId ?? this.bikeId,
      timestamp: timestamp ?? this.timestamp,
      litres: litres ?? this.litres,
      odometerKm: odometerKm ?? this.odometerKm,
      isFullTank: isFullTank ?? this.isFullTank,
      odometerWasReset: odometerWasReset ?? this.odometerWasReset,
      costInr: costInr ?? this.costInr,
      ocrConfidence: ocrConfidence ?? this.ocrConfidence,
      wasManuallyCorrected: wasManuallyCorrected ?? this.wasManuallyCorrected,
      correctedFields: correctedFields ?? this.correctedFields,
      odometerPhotoUrl: odometerPhotoUrl ?? this.odometerPhotoUrl,
      pumpMeterPhotoUrl: pumpMeterPhotoUrl ?? this.pumpMeterPhotoUrl,
      odometerOcrRawText: odometerOcrRawText ?? this.odometerOcrRawText,
      pumpMeterOcrRawText: pumpMeterOcrRawText ?? this.pumpMeterOcrRawText,
      authoritativeUpdatedAt:
          authoritativeUpdatedAt ?? this.authoritativeUpdatedAt,
    );
  }
}
