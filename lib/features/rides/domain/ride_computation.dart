// T-403 — finalization computation: distance, elevation, track blob.
//
// Pure domain logic: ordered ride points in, computed results out. No
// Drift, Firestore, repository, persistence, or network — the
// repository calls in at stop/finalise time, and the blob rides the
// existing sync queue. Deterministic and unit-testable: the same
// points always yield the same figures, and decoding a blob replays
// the exact stored track (T-403 D1: raw points stay the replay
// source; the blob is only their compressed transport).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'models/ride.dart';

/// Mean Earth radius in km for the haversine sum. Single constant so
/// every distance in the app agrees to the last metre.
const double earthRadiusKm = 6371.0;

/// Blob envelope version. Bumped only when the point layout changes;
/// decoders reject anything else rather than misreading a track.
const int trackBlobVersion = 1;

/// Finalization figures for one ride, computed from its retained raw
/// points in sequence order.
class RideComputation {
  const RideComputation({
    required this.distanceKm,
    required this.elevationGainM,
    required this.elevationLossM,
    required this.trackBlob,
  });

  /// Haversine sum over consecutive points, km. Zero for fewer than
  /// two points — never negative, never NaN.
  final double distanceKm;

  /// Uphill sum over consecutive altitude-bearing points, metres.
  /// Zero when no two consecutive points both carry altitude.
  final double elevationGainM;

  /// Downhill sum, metres, same sampling rule as the gain.
  final double elevationLossM;

  /// Base64 of the gzipped JSON track (see [encodeTrackBlob]).
  final String trackBlob;
}

/// Computes [RideComputation] for [points] in the given order.
/// Callers pass sequence order (never timestamps — provider time can
/// arrive out of order across callbacks).
RideComputation computeRide(List<RidePoint> points) {
  var distanceKm = 0.0;
  var gainM = 0.0;
  var lossM = 0.0;
  RidePoint? previous;
  for (final point in points) {
    if (previous != null) {
      distanceKm += _haversineKm(
        previous.latitude,
        previous.longitude,
        point.latitude,
        point.longitude,
      );
      final from = previous.altitudeMeters;
      final to = point.altitudeMeters;
      if (from != null && to != null) {
        final delta = to - from;
        if (delta > 0) {
          gainM += delta;
        } else {
          lossM -= delta;
        }
      }
    }
    previous = point;
  }
  return RideComputation(
    distanceKm: distanceKm,
    elevationGainM: gainM,
    elevationLossM: lossM,
    trackBlob: encodeTrackBlob(points),
  );
}

double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a.toDouble()));
}

double _radians(double degrees) => degrees * math.pi / 180.0;

/// Encodes [points] (sequence order) as a versioned, gzipped, base64
/// track blob. Compact arrays keep the payload small; field order is
/// fixed and positional. Inverse of [decodeTrackBlob].
String encodeTrackBlob(List<RidePoint> points) {
  final payload = {
    'v': trackBlobVersion,
    'points': [
      for (final p in points)
        [
          p.latitude,
          p.longitude,
          p.accuracyMeters,
          p.altitudeMeters,
          p.providerTimestamp.millisecondsSinceEpoch,
          p.observedAt.millisecondsSinceEpoch,
        ],
    ],
  };
  final json = jsonEncode(payload);
  final gzipped = GZipCodec().encode(utf8.encode(json));
  return base64Encode(gzipped);
}

/// Decodes a blob from [encodeTrackBlob] back to points for [rideId].
/// Throws [FormatException] on any version or shape mismatch — a blob
/// from another layout must never decode into a wrong track.
List<RidePoint> decodeTrackBlob(String rideId, String blob) {
  late final Map<String, dynamic> payload;
  try {
    final gzipped = base64Decode(blob);
    payload =
        jsonDecode(utf8.decode(GZipCodec().decode(gzipped)))
            as Map<String, dynamic>;
  } catch (error) {
    throw FormatException('unreadable track blob: $error');
  }
  if (payload['v'] != trackBlobVersion) {
    throw FormatException(
      'unsupported track blob version ${payload['v']}',
    );
  }
  final raw = payload['points'];
  if (raw is! List) {
    throw FormatException('track blob has no points list');
  }
  final points = <RidePoint>[];
  var sequence = 0;
  for (final entry in raw) {
    if (entry is! List || entry.length != 6) {
      throw FormatException('malformed track blob point');
    }
    sequence++;
    final lat = (entry[0] as num).toDouble();
    final lon = (entry[1] as num).toDouble();
    if (lat.isNaN ||
        lon.isNaN ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      throw FormatException('track blob point out of range');
    }
    points.add(
      RidePoint(
        rideId: rideId,
        sequence: sequence,
        latitude: lat,
        longitude: lon,
        accuracyMeters: (entry[2] as num?)?.toDouble(),
        altitudeMeters: (entry[3] as num?)?.toDouble(),
        providerTimestamp: DateTime.fromMillisecondsSinceEpoch(
          (entry[4] as num).toInt(),
        ),
        observedAt: DateTime.fromMillisecondsSinceEpoch(
          (entry[5] as num).toInt(),
        ),
      ),
    );
  }
  return points;
}
