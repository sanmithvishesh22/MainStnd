// T-407 — OEM battery-exemption advisory.
//
// Vendor battery optimizations can kill the recording service while
// its notification (T-401 Slice 3) stays silent about why. This file
// owns detection and rider guidance only: an exemption absence NEVER
// blocks recording (see [PrerequisiteFailure] — that contract is
// deliberate), it only surfaces honest, actionable guidance.
//
// No manifest entries: detection and the system battery-settings list
// need none. The direct system-dialog request (which would need the
// Play-restricted REQUEST_IGNORE_BATTERY_OPTIMIZATIONS permission)
// is intentionally not used — the rider acts in Settings instead.

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Rider-facing copy for the exemption advisory. Static: recording
/// has nothing live to report, so there is no per-state text.
const String batteryExemptionTitle = 'Background recording may stop';
const String batteryExemptionBody =
    'This phone limits background activity. Exempt MainStnd from '
    'battery optimization so rides keep recording.';
const String batteryExemptionAction = 'Open battery settings';

/// Test seam over battery-exemption platform reads. Production is
/// [PluginBatteryExemption]; tests inject a fake. Same shape as the
/// other T-401 seams: thin wrapper, no logic.
abstract class BatteryExemptionProbe {
  /// Whether the OS currently exempts the app from battery
  /// optimizations. False on failure — an unreadable state must read
  /// as unprotected, never as exempt.
  Future<bool> isExemptionGranted();

  /// Opens the system battery-optimization settings list where the
  /// rider exempts the app. Best-effort: failures are swallowed so a
  /// dead intent never breaks the panel.
  Future<void> openExemptionSettings();
}

/// Production probe over the already-vendored foreground-task plugin
/// (no new dependency, no platform code, no permission).
class PluginBatteryExemption implements BatteryExemptionProbe {
  @override
  Future<bool> isExemptionGranted() async {
    try {
      return await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> openExemptionSettings() async {
    try {
      await FlutterForegroundTask.openIgnoreBatteryOptimizationSettings();
    } catch (_) {
      // Best-effort by contract: the advisory stays either way.
    }
  }
}
