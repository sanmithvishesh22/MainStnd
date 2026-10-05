import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/fuel/domain/models/fill_up.dart';

/// `cloud_firestore` is still imported here deliberately. [FillUp.fromMap]
/// takes a plain map, but in production those maps come out of Firestore
/// with real `Timestamp` values in them, so the fixtures below keep using
/// `Timestamp` to prove `asDateTime` handles the shape that actually
/// arrives. The hand-rolled `DocumentSnapshot` fake this file used to
/// carry is gone: the model never touches a snapshot now, so there is
/// nothing left to fake.
Timestamp tsOf(String iso) => Timestamp.fromDate(DateTime.parse(iso));

void main() {
  final timestamp = tsOf('2026-08-12T00:00:00+05:30');

  /// Every field the model reads, so individual tests can remove one and
  /// assert on that removal alone.
  Map<String, dynamic> fullData() => <String, dynamic>{
    'timestamp': timestamp,
    'litres': 5.5,
    'odometerKm': 1050,
    'isFullTank': true,
    'odometerWasReset': true,
    'costInr': 600,
    'ocrConfidence': 0.87,
    'wasManuallyCorrected': true,
    'correctedFields': <String>['odometerKm'],
    'odometerPhotoUrl': 'gs://bucket/odo.jpg',
    'pumpMeterPhotoUrl': 'gs://bucket/pump.jpg',
    'odometerOcrRawText': '1050 km',
    'pumpMeterOcrRawText': '5.50 L  600.00',
  };

  FillUp parse(Map<String, dynamic> data, {String id = 'doc-1'}) =>
      FillUp.fromMap(id, data);

  group('fromMap — happy path', () {
    test('reads every field', () {
      final fillUp = parse(fullData());

      expect(fillUp.id, 'doc-1');
      expect(fillUp.timestamp, timestamp.toDate());
      expect(fillUp.litres, 5.5);
      expect(fillUp.odometerKm, 1050);
      expect(fillUp.isFullTank, isTrue);
      expect(fillUp.costInr, 600);
      expect(fillUp.ocrConfidence, 0.87);
      expect(fillUp.wasManuallyCorrected, isTrue);
      expect(fillUp.correctedFields, <String>['odometerKm']);
      expect(fillUp.odometerPhotoUrl, 'gs://bucket/odo.jpg');
      expect(fillUp.pumpMeterPhotoUrl, 'gs://bucket/pump.jpg');
      expect(fillUp.odometerOcrRawText, '1050 km');
      expect(fillUp.pumpMeterOcrRawText, '5.50 L  600.00');
    });

    test('parses the real dev fixture shape', () {
      // Mirrors users/test-user/bikes/test-bike/fillUps/test-fillup in
      // mainstnd-dev exactly as of 2026-08-23: seven fields, five of the
      // model's fields absent. Guards against someone "tidying" the
      // absent-field handling and breaking the one document that exists.
      final fillUp = parse(<String, dynamic>{
        'costInr': 550,
        'isFullTank': true,
        'litres': 5.55,
        'ocrConfidence': 0.95,
        'odometerKm': 5200,
        'timestamp': timestamp,
        'wasManuallyCorrected': false,
      }, id: 'test-fillup');

      expect(fillUp.litres, 5.55);
      expect(fillUp.odometerKm, 5200);
      expect(fillUp.correctedFields, isEmpty);
      expect(fillUp.odometerPhotoUrl, isNull);
      expect(fillUp.costPerLitre, closeTo(550 / 5.55, 1e-12));
    });

    test('a whole-number litres stored as int becomes a double', () {
      // Firestore returns whole numbers as int, so `as double` would
      // throw here. This is the specific case the `as num` read exists
      // for, and the reason it must not be "simplified".
      final data = fullData()..['litres'] = 5;
      final fillUp = parse(data);

      expect(fillUp.litres, 5.0);
      expect(fillUp.litres, isA<double>());
    });

    test('a DateTime timestamp parses as well as a Timestamp', () {
      // Firestore hands back Timestamp; the local Drift tables hand back
      // DateTime. Both reach this model once T-102 makes the local
      // database a read source, so asDateTime accepts either — this is
      // the case that covers the second branch.
      final data = fullData()..['timestamp'] = timestamp.toDate();

      expect(parse(data).timestamp, timestamp.toDate());
    });

    test('a fractional odometerKm is truncated, not rejected', () {
      // Documents current behaviour rather than endorsing it: toInt()
      // truncates toward zero, so 1050.9 km reads as 1050.
      final data = fullData()..['odometerKm'] = 1050.9;

      expect(parse(data).odometerKm, 1050);
    });
  });

  group('fromMap — absent optional fields', () {
    test('isFullTank defaults to false', () {
      final data = fullData()..remove('isFullTank');
      // Recorded for display only; it does not gate km/l maths (partial
      // fills are valid inputs under MainStnd consecutive-fill-up semantics).
      expect(parse(data).isFullTank, isFalse);
    });

    test('wasManuallyCorrected defaults to false', () {
      final data = fullData()..remove('wasManuallyCorrected');
      expect(parse(data).wasManuallyCorrected, isFalse);
    });

    test('correctedFields defaults to an empty list', () {
      final data = fullData()..remove('correctedFields');
      expect(parse(data).correctedFields, isEmpty);
    });

    test('costInr is null when absent and when explicitly null', () {
      expect(parse(fullData()..remove('costInr')).costInr, isNull);
      expect(parse(fullData()..['costInr'] = null).costInr, isNull);
    });

    test('ocrConfidence is null when absent, coerced when int', () {
      expect(parse(fullData()..remove('ocrConfidence')).ocrConfidence, isNull);
      expect(parse(fullData()..['ocrConfidence'] = 1).ocrConfidence, 1.0);
    });

    test('photo and OCR text fields are null when absent', () {
      final data = fullData()
        ..remove('odometerPhotoUrl')
        ..remove('pumpMeterPhotoUrl')
        ..remove('odometerOcrRawText')
        ..remove('pumpMeterOcrRawText');
      final fillUp = parse(data);

      expect(fillUp.odometerPhotoUrl, isNull);
      expect(fillUp.pumpMeterPhotoUrl, isNull);
      expect(fillUp.odometerOcrRawText, isNull);
      expect(fillUp.pumpMeterOcrRawText, isNull);
    });
  });

  group('fromMap — refuses bad documents', () {
    Matcher stateErrorSaying(List<String> fragments) => throwsA(
      isA<StateError>().having(
        (e) => e.message,
        'message',
        allOf(fragments.map(contains).toList()),
      ),
    );

    // The "document does not exist" case left this file along with the
    // snapshot: fromMap cannot be handed a null map, so absence is caught
    // one layer up now, where the repository checks doc.data() before it
    // maps (see ServiceIntervalRulesRepository.fetch).

    test('a missing timestamp throws and names the document', () {
      expect(
        () => parse(fullData()..remove('timestamp'), id: 'no-ts'),
        stateErrorSaying(<String>['no-ts', 'timestamp']),
      );
    });

    test('a non-Timestamp timestamp throws rather than guessing a date', () {
      // Stricter than ServiceRecord, which falls back to DateTime.now().
      // A fabricated date would reorder the fill-up history and produce
      // invented km/l figures either side of it.
      expect(
        () => parse(fullData()..['timestamp'] = '2026-08-12'),
        stateErrorSaying(<String>['timestamp']),
      );
    });

    test('a missing litres throws and flags the liters spelling trap', () {
      expect(
        () => parse(fullData()..remove('litres'), id: 'no-litres'),
        stateErrorSaying(<String>['no-litres', 'litres', 'liters']),
      );
    });

    test('the American spelling is not accepted as a substitute', () {
      // The exact shape of the doc that was sitting in mainstnd-dev: a
      // console write bypassed firestore.rules, so a payload the rules
      // would have rejected reached the read path. This must fail with a
      // named StateError, not an opaque type-cast error.
      final data = fullData()
        ..remove('litres')
        ..['liters'] = 5.2;

      expect(() => parse(data), stateErrorSaying(<String>['litres']));
    });

    test('a non-numeric litres throws', () {
      expect(
        () => parse(fullData()..['litres'] = '5.5'),
        stateErrorSaying(<String>['litres', 'String']),
      );
    });

    test('a missing odometerKm throws and names the field', () {
      expect(
        () => parse(fullData()..remove('odometerKm'), id: 'no-odo'),
        stateErrorSaying(<String>['no-odo', 'odometerKm']),
      );
    });
  });

  group('toFirestore', () {
    test('a minimal fill-up emits only the six always-present keys', () {
      final map = FillUp(
        id: 'x',
        timestamp: timestamp.toDate(),
        litres: 5.5,
        odometerKm: 1050,
        isFullTank: true,
      ).toFirestore();

      expect(map.keys.toSet(), <String>{
        'timestamp',
        'litres',
        'odometerKm',
        'isFullTank',
        'odometerWasReset',
        'wasManuallyCorrected',
      });
      // `id` is the document id, never a stored field.
      expect(map.containsKey('id'), isFalse);
    });

    test('a fully populated fill-up emits all thirteen stored keys', () {
      final map = parse(fullData()).toFirestore();
      expect(map.keys.toSet(), fullData().keys.toSet());
      expect(map, hasLength(13));
    });

    test('never emits the American spelling', () {
      final map = parse(fullData()).toFirestore();
      expect(map.containsKey('litres'), isTrue);
      expect(map.containsKey('liters'), isFalse);
    });

    test('writes timestamp back as a DateTime, which Firestore converts', () {
      // This asserted isA<Timestamp>() while the model built the Timestamp
      // itself. cloud_firestore converts a DateTime to a Firestore
      // timestamp on write, and handing it the DateTime is exactly what
      // removes the Firebase import from the model. What must not regress
      // is the value staying a real date rather than a string.
      final written = parse(fullData()).toFirestore()['timestamp'];

      expect(written, isA<DateTime>());
      expect(written, timestamp.toDate());
    });

    test('round-trips through fromMap unchanged', () {
      final original = parse(fullData());
      final reparsed = parse(original.toFirestore());

      expect(reparsed.timestamp, original.timestamp);
      expect(reparsed.litres, original.litres);
      expect(reparsed.odometerKm, original.odometerKm);
      expect(reparsed.isFullTank, original.isFullTank);
      expect(reparsed.costInr, original.costInr);
      expect(reparsed.ocrConfidence, original.ocrConfidence);
      expect(reparsed.wasManuallyCorrected, original.wasManuallyCorrected);
      expect(reparsed.correctedFields, original.correctedFields);
      expect(reparsed.odometerPhotoUrl, original.odometerPhotoUrl);
      expect(reparsed.pumpMeterPhotoUrl, original.pumpMeterPhotoUrl);
      expect(reparsed.odometerOcrRawText, original.odometerOcrRawText);
      expect(reparsed.pumpMeterOcrRawText, original.pumpMeterOcrRawText);
    });
  });

  group('costPerLitre', () {
    test('divides cost by litres', () {
      expect(parse(fullData()).costPerLitre, closeTo(600 / 5.5, 1e-12));
    });

    test('is null when no cost was recorded', () {
      expect(parse(fullData()..remove('costInr')).costPerLitre, isNull);
    });

    test('is null rather than infinite when litres is zero', () {
      final fillUp = FillUp(
        id: 'x',
        timestamp: timestamp.toDate(),
        litres: 0,
        odometerKm: 1050,
        isFullTank: false,
        costInr: 600,
      );
      expect(fillUp.costPerLitre, isNull);
    });
  });

  group('copyWith', () {
    test('changes one field and preserves the rest', () {
      final original = parse(fullData());
      final updated = original.copyWith(odometerKm: 2000);

      expect(updated.odometerKm, 2000);
      expect(updated.litres, original.litres);
      expect(updated.timestamp, original.timestamp);
      expect(updated.correctedFields, original.correctedFields);
    });

    test('preserves the document id, which is not a parameter', () {
      expect(
        parse(fullData(), id: 'keep-me').copyWith(litres: 9).id,
        'keep-me',
      );
    });
  });
}
