import 'package:cloud_firestore/cloud_firestore.dart';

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
  });

  final int serviceNumber;
  final String serviceLabel;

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
    );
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
  });

  final String vehicleId;

  /// economy | mid-range | premium — used for cost-tier benchmarking
  /// (schema v1.1, Section 4a), not by the reminder calculator.
  final String costTier;

  /// Sorted ascending by serviceNumber — see
  /// [ServiceIntervalRule.fromFirestore], which sorts on read so
  /// callers never have to re-sort.
  final List<ServiceScheduleEntry> serviceSchedule;

  factory ServiceIntervalRule.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError('ServiceIntervalRule.fromFirestore called on a non-existent document');
    }
    final scheduleRaw = (data['serviceSchedule'] as List<dynamic>? ?? const []);
    final schedule = scheduleRaw
        .map((e) => ServiceScheduleEntry.fromMap(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.serviceNumber.compareTo(b.serviceNumber));

    return ServiceIntervalRule(
      vehicleId: doc.id,
      costTier: data['costTier'] as String,
      serviceSchedule: schedule,
    );
  }
}
