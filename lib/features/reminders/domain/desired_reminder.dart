// T-315 — desired-reminder model, ID strategy, copy, and builders.
//
// Pure Dart: no Flutter, no Firebase, no plugins. Everything here is
// deterministic and unit-testable. The scheduler turns these into
// plugin calls; main.dart builds them from providers.

/// Reminder families. The string prefix namespaces every ID.
enum ReminderCategory {
  service('svc'),
  insurance('ins'),
  puc('puc'),
  coverage('cov');

  const ReminderCategory(this.prefix);

  final String prefix;
}

/// One desired scheduled notification: fire [title]/[body] at [fireAt].
/// Past [fireAt] means "due now" — the scheduler fires it immediately
/// once (fire-once memory), never repeatedly.
class DesiredReminder {
  const DesiredReminder({
    required this.id,
    required this.ownerUid,
    required this.category,
    required this.fireAt,
    required this.title,
    required this.body,
  });

  /// Deterministic string id, namespaced `family:uid:...`.
  final String id;
  final String ownerUid;
  final ReminderCategory category;
  final DateTime fireAt;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is DesiredReminder &&
      other.id == id &&
      other.fireAt == fireAt &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, fireAt, title, body);
}

/// Locked lead-time defaults (days). Rider-editable via settings; these
/// are the initial values only, never hard-coded into scheduling after
/// the settings model exists.
class ReminderLeadDefaults {
  static const int serviceDays = 7;
  static const int insuranceDays = 30;
  static const int pucDays = 30;
  static const int coverageDays = 0;
}

/// Notification-ID strategy (documented, deterministic).
///
/// String ids `svc:<uid>:<bikeId>:<serviceNumber>`,
/// `doc:<uid>:<bikeId>:<documentId>`, `cov:<uid>:<captureId>` namespace
/// every family by account so two users can never collide. The Android
/// plugin needs integer ids in signed 32-bit range (it rejects anything
/// outside [-2^31, 2^31 - 1]): FNV-1a masked to 31 bits over the string
/// id. 31 bits over namespaced unique strings is collision-safe at this
/// scale; a collision would replace (never duplicate) a notification.

/// FNV-1a hash masked to non-negative signed 32-bit range, stable
/// across processes and platforms.
int reminderIntId(String id) {
  var hash = 0x811c9dc5;
  for (var i = 0; i < id.length; i++) {
    hash ^= id.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash;
}

String serviceReminderId(String uid, String bikeId, int serviceNumber) =>
    'svc:$uid:$bikeId:$serviceNumber';

String documentReminderId(String uid, String bikeId, String documentId) =>
    'doc:$uid:$bikeId:$documentId';

String coverageReminderId(String uid, int captureId) =>
    'cov:$uid:$captureId';

/// True when [id] names a reminder owned by [ownerUid].
///
/// The family prefix is fixed (`svc`/`doc`/`cov`) and Firebase UIDs
/// contain no colons, so `family:uid:` is an unambiguous owner
/// boundary. Used to scope delivery-memory cleanup on sign-out without
/// a schema migration (the deliveries table keys on the id itself).
bool reminderBelongsTo(String id, String ownerUid) {
  return id.startsWith('svc:$ownerUid:') ||
      id.startsWith('doc:$ownerUid:') ||
      id.startsWith('cov:$ownerUid:');
}

/// Copy builders. Concise, user-facing, honest: bike context and
/// obligation named, identifying numbers never included
/// (Security_and_Access.md), estimated wording never claims history.
class ReminderCopy {
  static DesiredReminder service({
    required String uid,
    required String bikeId,
    required int serviceNumber,
    required String serviceLabel,
    required String bikeLabel,
    required bool isEstimated,
    required bool isOverdue,
    required DateTime fireAt,
    String? serviceType,
  }) {
    final estimated = isEstimated ? 'Estimated ' : '';
    return DesiredReminder(
      id: serviceReminderId(uid, bikeId, serviceNumber),
      ownerUid: uid,
      category: ReminderCategory.service,
      fireAt: fireAt,
      title: isOverdue ? 'Service overdue' : 'Service due',
      body:
          '$estimated$serviceLabel${_serviceClassificationSuffix(serviceType)} for your $bikeLabel is ${isOverdue ? 'overdue' : 'due'}.',
    );
  }

  /// Suffix appended to a service label in user-facing copy so the
  /// classification is visible: " (Free)" / " (Paid)" / " (Not classified)".
  /// Null/unknown yields the neutral suffix — never invents Free or Paid.
  static String _serviceClassificationSuffix(String? serviceType) {
    switch (serviceType) {
      case 'free':
        return ' (Free)';
      case 'paid':
        return ' (Paid)';
      default:
        return ' (Not classified)';
    }
  }

  static DesiredReminder document({
    required String uid,
    required String bikeId,
    required String documentId,
    required bool isInsurance,
    required String typeLabel,
    required int daysLeft,
    required DateTime fireAt,
  }) {
    return DesiredReminder(
      id: documentReminderId(uid, bikeId, documentId),
      ownerUid: uid,
      category: isInsurance
          ? ReminderCategory.insurance
          : ReminderCategory.puc,
      fireAt: fireAt,
      title: isInsurance ? 'Insurance expiring' : 'PUC expiring',
      body: daysLeft <= 0
          ? 'Your $typeLabel has expired.'
          : 'Your $typeLabel expires in $daysLeft day${daysLeft == 1 ? '' : 's'}.',
    );
  }

  static DesiredReminder coverage({
    required String uid,
    required int captureId,
    required String brand,
    required String model,
    required DateTime fireAt,
  }) {
    return DesiredReminder(
      id: coverageReminderId(uid, captureId),
      ownerUid: uid,
      category: ReminderCategory.coverage,
      fireAt: fireAt,
      title: 'Service info available',
      body:
          'Service information is now available for your $brand $model.',
    );
  }
}

/// Builds the desired service reminder from plain inputs (main.dart maps
/// T-307 types to these primitives so this feature never imports
/// another feature). Returns null when unschedulable.
///
/// Schedulability: a time dimension ([daysRemaining]) yields a fire
/// date of `now + daysRemaining − lead`; km-only rules ([daysRemaining]
/// null) cannot schedule advance reminders without odometer telemetry,
/// so they yield null — except an already-fired km trigger
/// ([kmRemaining] ≤ 0), which is due now and fires immediately once.
DesiredReminder? buildServiceDesired({
  required String uid,
  required String bikeId,
  required String bikeLabel,
  required int serviceNumber,
  required String serviceLabel,
  required int? kmRemaining,
  required int? daysRemaining,
  required bool isOverdue,
  required bool isEstimated,
  required int leadDays,
  required DateTime now,
  String? serviceType,
}) {
  if (daysRemaining != null) {
    final dueDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: daysRemaining));
    final fireAt = dueDate.subtract(Duration(days: leadDays));
    return ReminderCopy.service(
      uid: uid,
      bikeId: bikeId,
      serviceNumber: serviceNumber,
      serviceLabel: serviceLabel,
      bikeLabel: bikeLabel,
      isEstimated: isEstimated,
      isOverdue: isOverdue,
      fireAt: fireAt,
      serviceType: serviceType,
    );
  }
  if (kmRemaining != null && kmRemaining <= 0) {
    return ReminderCopy.service(
      uid: uid,
      bikeId: bikeId,
      serviceNumber: serviceNumber,
      serviceLabel: serviceLabel,
      bikeLabel: bikeLabel,
      isEstimated: isEstimated,
      isOverdue: true,
      fireAt: now,
      serviceType: serviceType,
    );
  }
  return null;
}

/// Builds the desired document reminder. Null when the category is
/// disabled — callers filter by settings first; this function only
/// computes timing and copy.
DesiredReminder buildDocumentDesired({
  required String uid,
  required String bikeId,
  required String documentId,
  required bool isInsurance,
  required String typeLabel,
  required DateTime expiryDate,
  required int leadDays,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final expiryDay = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
  final daysLeft = expiryDay.difference(today).inDays;
  return ReminderCopy.document(
    uid: uid,
    bikeId: bikeId,
    documentId: documentId,
    isInsurance: isInsurance,
    typeLabel: typeLabel,
    daysLeft: daysLeft,
    fireAt: expiryDay.subtract(Duration(days: leadDays)),
  );
}
