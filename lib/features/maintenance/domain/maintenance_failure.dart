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
