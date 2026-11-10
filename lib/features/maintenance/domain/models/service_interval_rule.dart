import '../maintenance_failure.dart';

/// One `maintenanceItems[]` entry within a `ServiceScheduleEntry`.
///
/// Mirrors serviceIntervalRules/{vehicleId}.serviceSchedule[].maintenanceItems[]
/// per schema v1.1 — see Section 4 of MainStnd_Firestore_Schema_v1.1.docx.
class MaintenanceItem {
  const MaintenanceItem({
    required this.item,
    required this.action,
    required this.priority,
    this.itemType,
    this.notes,
  });

  /// Free-text display label, e.g. "Engine oil". Not a lookup key —
  /// use [itemType] for that.
  final String item;

  /// One of: inspect, replace, adjust, lubricate, clean, check.
  final String action;

  /// Controlled cost-lookup key (schema v1.1, Section 4a). Only
  /// non-null when [action] is "replace" or "adjust" — every other
  /// action is not separately priced on a typical job sheet, so this
  /// is intentionally null for inspect/check/clean/lubricate.
  final String? itemType;

  /// One of: required, recommended.
  final String priority;

  final String? notes;

  factory MaintenanceItem.fromMap(Map<String, dynamic> map) {
    return MaintenanceItem(
      item: map['item'] as String,
      action: map['action'] as String,
      priority: map['priority'] as String,
      itemType: map['itemType'] as String?,
      notes: map['notes'] as String?,
    );
  }
}

/// One entry in `serviceSchedule[]` — a single numbered service visit
/// (e.g. "1st Free Service") and its checklist.
class ServiceScheduleEntry {
  const ServiceScheduleEntry({
    required this.serviceNumber,
    required this.serviceLabel,
    required this.maintenanceItems,
    this.intervalKm,
    this.intervalDays,
    this.serviceType,
  });

  final int serviceNumber;
  final String serviceLabel;

  /// Brand-supplied service classification: `free` or `paid`.
  ///
  /// Null when the configured rule did not supply a valid type (missing,
  /// blank, or an unrecognized value). Never inferred from the service
  /// number, label, position, interval, or maintenance items — a missing
  /// or invalid configured type is reported as uncertain (`null`), never
  /// silently defaulted to `free` or `paid`.
  ///
  /// Entries derived by [ReminderCalculator.nextDueEntry] beyond the last
  /// configured service are explicitly `paid`.
  final String? serviceType;

  /// Odometer threshold (from vehicle purchase, km 0) at which this
  /// service is due. Null if this service is only time-triggered.
  final int? intervalKm;

  /// Days-from-purchase threshold at which this service is due. Null
  /// if this service is only distance-triggered.
  ///
  /// Per schema v1.1 Section 4: "When both intervalKm and
  /// intervalDays are present, the application evaluates whichever
  /// trigger occurs first" — see ReminderCalculator, which implements
  /// exactly that rule.
  final int? intervalDays;

  final List<MaintenanceItem> maintenanceItems;

  factory ServiceScheduleEntry.fromMap(Map<String, dynamic> map) {
    final itemsRaw = (map['maintenanceItems'] as List<dynamic>? ?? const []);
    return ServiceScheduleEntry(
      serviceNumber: (map['serviceNumber'] as num).toInt(),
      serviceLabel: map['serviceLabel'] as String,
      intervalKm: (map['intervalKm'] as num?)?.toInt(),
      intervalDays: (map['intervalDays'] as num?)?.toInt(),
      maintenanceItems: itemsRaw
          .map((e) => MaintenanceItem.fromMap(e as Map<String, dynamic>))
          .toList(),
      serviceType: _serviceTypeFromMap(map),
    );
  }

  /// Parses the brand-supplied [serviceType]. Only `free` and `paid` are
  /// valid; anything else (missing, blank, unrecognized) is reported as
  /// uncertain (`null`) rather than silently defaulted, so a legacy or
  /// incomplete configured entry never invents a classification.
  static String? _serviceTypeFromMap(Map<String, dynamic> map) {
    final raw = map['serviceType'];
    if (raw is! String) return null;
    if (raw == 'free') return 'free';
    if (raw == 'paid') return 'paid';
    return null;
  }
}

/// `serviceIntervalRules/{vehicleId}` — the full document.
///
/// Server-authoritative; clients only ever read this (see
/// firestore.rules — `allow write: if false` on this collection).
class ServiceIntervalRule {
  const ServiceIntervalRule({
    required this.vehicleId,
    required this.costTier,
    required this.serviceSchedule,
    required this.source,
    required this.lastVerified,
  });

  final String vehicleId;

  /// economy | mid-range | premium — used for cost-tier benchmarking
  /// (schema v1.1, Section 4a), not by the reminder calculator.
  final String costTier;

  /// Sorted ascending by serviceNumber — see
  /// [ServiceIntervalRule.fromMap], which sorts on read so
  /// callers never have to re-sort.
  final List<ServiceScheduleEntry> serviceSchedule;

  /// Where the rule was taken from — the nested `source` map of schema v1.1
  /// Section 4. T-112.
  ///
  /// Kept as the raw map deliberately. Its keys are not uniform across the
  /// three reference collections — `sourcePages` is a string list here and
  /// `sourcePage` is a number on vehicles, which is the same asymmetry that
  /// stopped T-101 sharing a table — so a typed value object would have to
  /// model the divergence for a reader that does not exist yet. Non-nullable:
  /// T-112 treats provenance exactly as [costTier] is treated.
  final Map<String, dynamic> source;

  /// The date MainStnd last verified this rule, `YYYY-MM-DD`. T-112.
  ///
  /// Required rather than nullable-with-an-empty-display: a service interval
  /// or warranty window the rider cannot trace is one they should not act on,
  /// so a rule without provenance is not a rule this product may show. There
  /// is deliberately no unverified state, no confidence score and no staleness
  /// warning anywhere on this path — unverified values never ship at all.
  final String lastVerified;

  /// The only values `costTier` may hold, per schema v1.1 Section 4a.
  ///
  /// Here rather than as a CHECK constraint on the column: T-101 left that
  /// constraint off deliberately — see the `costTier` column comment in
  /// app_database.dart — because a CHECK aborts T-102's whole hydration
  /// transaction with an opaque Drift exception, whereas the parser can raise
  /// a typed, rider-safe failure that names the document.
  static const Set<String> _costTiers = <String>{
    'economy',
    'mid-range',
    'premium',
  };

  /// [id] is the document id, which *is* the vehicleId — schema v1.1 §9
  /// lists the field duplicating it inside the document as removed, so
  /// the id is the only place it lives.
  ///
  /// Throws [MalformedReferenceDataFailure] when `costTier` holds anything
  /// outside [_costTiers] — T-103 — and when either provenance field is
  /// absent, blank or the wrong type — T-112. Read as `Object?` and
  /// type-tested rather than cast, which is the shape FillUp.fromMap already
  /// uses and for the reason it already gives: a bare cast surfaces an opaque
  /// "Null is not a subtype of String" from inside the parse, with no field
  /// name and no document id in it.
  ///
  /// An absent or null `costTier`, `source` or `lastVerified` cannot reach here
  /// in production — all three columns are NOT NULL and the hydrator casts
  /// before the write — so this is not T-113. T-113 owns that case, one layer
  /// earlier, in the hydrator. What NOT NULL does not stop, and what these
  /// checks are actually for, is a blank string or an empty map.
  factory ServiceIntervalRule.fromMap(String id, Map<String, dynamic> data) {
    // Before the schedule parse: a bad tier is cheaper to reject than a
    // schedule is to walk, and the failure names the document either way.
    final Object? tier = data['costTier'];
    if (tier is! String || !_costTiers.contains(tier)) {
      throw MalformedReferenceDataFailure(
        field: 'costTier',
        vehicleId: id,
        offendingValue: tier,
      );
    }

    // T-112, in the same place and by the same rule as the tier. The nested
    // keys of `source` are not checked here: the converter already refuses to
    // emit a document whose source fields are blank, and this layer's job is
    // that nothing along the path drops what the converter produced.
    final Object? source = data['source'];
    if (source is! Map<String, dynamic> || source.isEmpty) {
      throw MalformedReferenceDataFailure(
        field: 'source',
        vehicleId: id,
        offendingValue: source,
      );
    }

    final Object? lastVerified = data['lastVerified'];
    if (lastVerified is! String || lastVerified.trim().isEmpty) {
      throw MalformedReferenceDataFailure(
        field: 'lastVerified',
        vehicleId: id,
        offendingValue: lastVerified,
      );
    }

    final scheduleRaw = (data['serviceSchedule'] as List<dynamic>? ?? const []);
    final schedule =
        scheduleRaw
            .map((e) => ServiceScheduleEntry.fromMap(e as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.serviceNumber.compareTo(b.serviceNumber));

    return ServiceIntervalRule(
      vehicleId: id,
      costTier: tier,
      serviceSchedule: schedule,
      source: source,
      lastVerified: lastVerified,
    );
  }
}
