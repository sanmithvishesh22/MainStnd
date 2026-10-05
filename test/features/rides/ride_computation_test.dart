// T-403 — finalization computation tests.
//
// Pure domain checks over hand-built points: haversine distance
// against known values, empty/single-point zeroes, elevation
// gain/loss with null altitudes skipped, and track-blob round-trip
// plus every rejection shape. No database, no GPS, no sync.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/rides/domain/models/ride.dart';
import 'package:mainstnd/features/rides/domain/ride_computation.dart';

/// Hand-built blob envelope for rejection tests.
String blobWith({required Object version, required Object points}) {
  final json = jsonEncode({'v': version, 'points': points});
  return base64Encode(GZipCodec().encode(utf8.encode(json)));
}

String blobWithVersion(int version) => blobWith(version: version, points: []);
String blobWithPoints(List<List<Object?>> points) =>
    blobWith(version: 1, points: points);

RidePoint point(
  double lat,
  double lon, {
  double? alt,
  DateTime? at,
}) {
  final time = at ?? DateTime(2026, 10, 2, 12);
  return RidePoint(
    rideId: 'ride-1',
    sequence: 0,
    latitude: lat,
    longitude: lon,
    accuracyMeters: 5.0,
    altitudeMeters: alt,
    providerTimestamp: time,
    observedAt: time,
  );
}

void main() {
  test('one degree of longitude at the equator is ~111.195 km', () {
    final computation = computeRide([
      point(0.0, 0.0),
      point(0.0, 1.0),
    ]);
    expect(computation.distanceKm, closeTo(111.195, 0.001));
  });

  test('one degree of latitude is ~111.195 km', () {
    final computation = computeRide([
      point(0.0, 77.0),
      point(1.0, 77.0),
    ]);
    expect(computation.distanceKm, closeTo(111.195, 0.001));
  });

  test('distance sums consecutive legs, never timestamps', () {
    final computation = computeRide([
      point(12.0, 77.0, at: DateTime(2026, 10, 2, 12, 0, 10)),
      point(12.1, 77.0, at: DateTime(2026, 10, 2, 12, 0, 0)),
      point(12.1, 77.1, at: DateTime(2026, 10, 2, 12, 0, 5)),
    ]);
    // 0.1° latitude + 0.1° longitude at ~12°N in arrival order.
    expect(computation.distanceKm, closeTo(21.99, 0.05));
    expect(computation.distanceKm, greaterThan(0));
  });

  test('empty and single-point tracks compute zero', () {
    expect(computeRide(const []).distanceKm, 0.0);
    expect(computeRide([point(12.0, 77.0)]).distanceKm, 0.0);
    expect(computeRide(const []).elevationGainM, 0.0);
    expect(computeRide(const []).elevationLossM, 0.0);
  });

  test('elevation gain and loss accumulate over altitude-bearing legs',
      () {
    final computation = computeRide([
      point(12.0, 77.0, alt: 900.0),
      point(12.1, 77.0, alt: 915.0),
      point(12.2, 77.0, alt: 905.0),
    ]);
    expect(computation.elevationGainM, 15.0);
    expect(computation.elevationLossM, 10.0);
  });

  test('legs touching a null altitude are skipped, never zeroed', () {
    final computation = computeRide([
      point(12.0, 77.0, alt: 900.0),
      point(12.1, 77.0),
      point(12.2, 77.0, alt: 920.0),
    ]);
    expect(computation.elevationGainM, 0.0);
    expect(computation.elevationLossM, 0.0);
    expect(computation.distanceKm, greaterThan(0));
  });

  test('blob round-trips the exact track for the ride', () {
    final points = [
      point(12.9716, 77.5946, alt: 921.0),
      point(12.9720, 77.5950),
    ];
    final blob = encodeTrackBlob(points);
    expect(blob, isNotEmpty);

    final back = decodeTrackBlob('ride-9', blob);
    expect(back.map((p) => p.rideId), ['ride-9', 'ride-9']);
    expect(back.map((p) => p.sequence), [1, 2]);
    expect(back.first.latitude, 12.9716);
    expect(back.first.altitudeMeters, 921.0);
    expect(back.last.accuracyMeters, 5.0);
    expect(
      back.first.providerTimestamp,
      DateTime(2026, 10, 2, 12),
    );
  });

  test('blob rejects wrong versions, garbage, and bad points', () {
    expect(() => decodeTrackBlob('r', 'not-base64!!'), throwsFormatException);
    expect(
      () => decodeTrackBlob('r', encodeTrackBlob(const [])),
      returnsNormally,
    );
    // Hand-built envelope with a future version.
    final future = blobWithVersion(99);
    expect(() => decodeTrackBlob('r', future), throwsFormatException);
    // Out-of-range coordinate inside a well-formed envelope.
    final wild = blobWithPoints([
      [95.0, 0.0, null, null, 1, 1],
    ]);
    expect(() => decodeTrackBlob('r', wild), throwsFormatException);
  });
}
