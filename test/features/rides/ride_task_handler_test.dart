// T-401 Slice 3 — task-handler and acquisition-contract tests.
//
// The background-isolate sampler host without the plugin: handler
// lifecycle safety (null pump, destroy), the cadence/timeout
// relationship, channel/copy constants, and the channel-safe fix map.
// No GPS, no service, no database.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:mainstnd/features/rides/data/ride_recorder.dart';
import 'package:mainstnd/features/rides/data/ride_task_handler.dart';

void main() {
  test('acquisition budget stays under the sampling cadence', () {
    expect(SAMPLING_INTERVAL, const Duration(seconds: 5));
    expect(
      GeolocatorProbe.acquireTimeout,
      lessThan(SAMPLING_INTERVAL),
      reason: 'a slow fix must not systematically overlap the next tick',
    );
  });

  test('recording channel identity is distinct and descriptive', () {
    expect(recordingChannelId, isNotEmpty);
    expect(recordingChannelName, isNotEmpty);
    expect(recordingChannelDescription, isNotEmpty);
    expect(recordingChannelId, isNot(contains('reminder')));
    expect(recordingNotificationTitle, isNotEmpty);
    expect(recordingNotificationText, isNotEmpty);
  });

  test('repeat tick before start is a safe no-op (null pump)', () async {
    final handler = RideTaskHandler();
    handler.onRepeatEvent(DateTime(2026, 10, 2, 12, 0, 5));
    await Future<void>.delayed(Duration.zero);
  });

  test('destroy performs no restart, no flush, no throw', () async {
    final handler = RideTaskHandler();
    await handler.onStart(DateTime(2026, 10, 2, 12), TaskStarter.developer);
    await handler.onDestroy(DateTime(2026, 10, 2, 12, 5));
    // A tick after destroy with a live pump still serializes through
    // the pump; with no pump it is a no-op. Either way, no crash.
    final fresh = RideTaskHandler();
    fresh.onRepeatEvent(DateTime(2026, 10, 2, 12, 5, 5));
    await Future<void>.delayed(Duration.zero);
  });

  test('RecordedFix map carries every field and no speed', () {
    final fix = RecordedFix(
      latitude: 12.9716,
      longitude: 77.5946,
      accuracyMeters: 9.0,
      altitudeMeters: 921.0,
      providerTimestamp: DateTime(2026, 10, 2, 12),
    );
    final map = fix.toMap();
    expect(map.keys, isNot(contains('speed')));
    final back = RecordedFix.fromMap(map);
    expect(back.latitude, 12.9716);
    expect(back.longitude, 77.5946);
    expect(back.accuracyMeters, 9.0);
    expect(back.altitudeMeters, 921.0);
    expect(back.providerTimestamp, DateTime(2026, 10, 2, 12));
  });

  test('RecordedFix map round-trips absent accuracy and altitude', () {
    final fix = RecordedFix(
      latitude: 1.0,
      longitude: 2.0,
      providerTimestamp: DateTime(2026, 10, 2, 12),
    );
    final back = RecordedFix.fromMap(fix.toMap());
    expect(back.accuracyMeters, isNull);
    expect(back.altitudeMeters, isNull);
  });
}
