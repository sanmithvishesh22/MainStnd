/// Typed failure for maintenance-feature data operations (service
/// interval rules, service records).
///
/// Mirrors the shape of `AuthFailure` (features/auth/domain) as
/// inferred from its usage — a `code` + user-facing `message`. If
/// `AuthFailure` is actually a sealed/freezed class rather than a
/// plain one, adjust this to match once you can compare them
/// side-by-side; this was written without seeing that file directly.
class MaintenanceFailure implements Exception {
  const MaintenanceFailure({required this.code, required this.message});

  final String code;
  final String message;

  /// `serviceIntervalRules/{vehicleId}` has no document — either the
  /// Vehicle Resolver returned a vehicleId that doesn't have rules
  /// data seeded yet, or the vehicle genuinely isn't in the catalog.
  /// UI should treat this as "we don't have service data for this
  /// bike yet," not as a generic error.
  factory MaintenanceFailure.noServiceRulesForVehicle(String vehicleId) {
    return MaintenanceFailure(
      code: 'no-service-rules-for-vehicle',
      message:
          'We don\'t have a service schedule for this vehicle yet. '
          'Reminders will be available once it\'s added to our catalog.',
    );
  }

  factory MaintenanceFailure.unknown(Object error) {
    return MaintenanceFailure(
      code: 'unknown',
      message:
          'Something went wrong loading maintenance data. Please try again.',
    );
  }

  @override
  String toString() => 'MaintenanceFailure($code): $message';
}

/// T-103 — a reference document that reached the parser carrying a value
/// outside the set its field allows.
///
/// A subclass rather than another `code` string, because T-103's second
/// criterion requires the malformed case to be distinguishable by type
/// rather than by matching a string. `on MaintenanceFailure` in
/// service_interval_rules_repository.dart:49 catches subtypes, so this escapes
/// that repository unflattened with no change there at all.
///
/// Deliberately not a sealed hierarchy. Sealing [MaintenanceFailure] would
/// force all five existing throw sites through new variants, two of them
/// owner-tier, break the `.code` assertion the no-rules test already makes,
/// and grow the error taxonomy Phases.md rules out for Phase 1.
class MalformedReferenceDataFailure extends MaintenanceFailure {
  const MalformedReferenceDataFailure({
    required this.field,
    required this.vehicleId,
    required this.offendingValue,
  }) : super(
         code: 'malformed-reference-data',
         // Rider-facing, so it names neither the field, the value, the
         // document id, nor any exception text. T-103: never show a rider a
         // raw technical error, and never hide it from the log — the log gets
         // all of it from [toString].
         message:
             'Some of our service data for this bike looks wrong, so its '
             'reminders may be incomplete. We are fixing it.',
       );

  /// The offending document field, e.g. `costTier`. Typed on purpose: the
  /// test reads this instead of matching the message text.
  final String field;

  /// The `serviceIntervalRules` document id, which *is* the vehicleId.
  final String vehicleId;

  /// Exactly what was found, kept for the log. `Object?` because the value
  /// that failed need not be a String — that is often why it failed.
  final Object? offendingValue;

  @override
  String toString() =>
      'MalformedReferenceDataFailure($code): $field=$offendingValue '
      'on vehicleId=$vehicleId — $message';
}
