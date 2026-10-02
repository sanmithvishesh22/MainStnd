import '../../../../core/firestore/timestamps.dart';

/// `users/{userId}/bikes/{bikeId}/serviceRecords/{recordId}` — an
/// actual service the user had done, as opposed to
/// [ServiceScheduleEntry] which is the OEM-recommended schedule.
///
/// Note: unlike `bikes/{bikeId}`, firestore.rules does NOT apply a
/// `hasOnly()` allowlist to this collection — only serviceType,
/// odometerKm, and costInr are validated. That means [serviceDate]
/// and [serviceNumber] below are safe to add without any rules change
/// (confirmed against the deployed rules file, Aug 2026).
class ServiceRecord {
  const ServiceRecord({
    required this.id,
    required this.serviceType,
    required this.odometerKm,
    required this.serviceDate,
    this.costInr,
    this.serviceNumber,
    this.maintenanceItems = const [],
    this.workshop,
    this.notes,
    this.isScheduledRepair,
  });

  final String id;

  /// Free-text description of what was serviced (e.g. "1st Free
  /// Service", "Oil change"). Required by firestore.rules.
  final String serviceType;

  final int odometerKm;

  /// When the service happened — required for the time-based half of
  /// the dual trigger. Not enforced by firestore.rules (only
  /// serviceType/odometerKm/costInr are validated there), so older
  /// records created before this field existed may not have it; treat
  /// as optional at the storage layer even though the constructor
  /// requires it — see [ServiceRecord.fromMap]'s fallback.
  final DateTime serviceDate;

  final num? costInr;

  /// Which numbered service (from serviceIntervalRules.serviceSchedule)
  /// this record fulfills, if known. Optional and not schema-enforced
  /// — when present, ReminderCalculator uses it for exact matching;
  /// when absent (e.g. older records, or off-schedule/unscheduled
  /// work), it falls back to a completed-count heuristic. See
  /// ReminderCalculator's doc comment for the full explanation.
  final int? serviceNumber;

  /// Maintenance item identifiers serviced (T-305). These are the
  /// reference-rule keys (`MaintenanceItem.itemType` where present,
  /// else the item label) — the same identifiers the reference
  /// interval rules use, so history reconciles against the schedule.
  /// Empty for older records and unscheduled work.
  final List<String> maintenanceItems;

  /// Workshop or mechanic, free text. Never validated.
  final String? workshop;

  /// Rider notes, free text. Never validated.
  final String? notes;

  /// True for scheduled service, false for repair. Null when unknown
  /// (e.g. older records). Never validated.
  final bool? isScheduledRepair;

  factory ServiceRecord.fromMap(String id, Map<String, dynamic> data) {
    return ServiceRecord(
      id: id,
      serviceType: data['serviceType'] as String,
      odometerKm: (data['odometerKm'] as num).toInt(),
      costInr: data['costInr'] as num?,
      serviceNumber: (data['serviceNumber'] as num?)?.toInt(),
      maintenanceItems:
          (data['maintenanceItems'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      workshop: data['workshop'] as String?,
      notes: data['notes'] as String?,
      isScheduledRepair: data['isScheduledRepair'] as bool?,
      // Fallback for any record missing serviceDate (not
      // rules-enforced, so this is a real possibility, not
      // defensive-for-its-own-sake): fall back to the Firestore
      // document's own creation time isn't available client-side, so
      // fall back to "now" rather than throwing — this only affects
      // the time-trigger half of the calculation, and an inaccurate
      // date is far less harmful than crashing the reminders screen.
      serviceDate: asDateTime(data['serviceDate']) ?? DateTime.now(),
    );
  }

  /// cloud_firestore turns a `DateTime` into a Firestore timestamp on
  /// write, so [serviceDate] needs no wrapping — which is what lets this
  /// file drop the Firebase import entirely. The `orderBy('serviceDate')`
  /// in ServiceRecordsRepository still sorts on a real timestamp.
  Map<String, dynamic> toFirestore() {
    return {
      'serviceType': serviceType,
      'odometerKm': odometerKm,
      'serviceDate': serviceDate,
      if (costInr != null) 'costInr': costInr,
      if (serviceNumber != null) 'serviceNumber': serviceNumber,
      if (maintenanceItems.isNotEmpty) 'maintenanceItems': maintenanceItems,
      if (workshop != null) 'workshop': workshop,
      if (notes != null) 'notes': notes,
      if (isScheduledRepair != null) 'isScheduledRepair': isScheduledRepair,
    };
  }
}
