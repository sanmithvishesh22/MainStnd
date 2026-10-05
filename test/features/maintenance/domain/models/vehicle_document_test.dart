// Document date-parsing regression tests (restore defect: Firestore
// delivers stored timestamps as Timestamp objects, which the parser
// rejected with "missing date").
//
// Pure model checks with real Timestamp values for both issueDate and
// expiryDate — the exact wire shape the worker-written T315 fixture
// carries. No database, no network.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/maintenance/domain/models/vehicle_document.dart';

Map<String, dynamic> _doc({required Object issueDate, required Object expiryDate}) => {
  'docType': 'puc',
  'docNumber': 'T315PUC20261002A1',
  'issueDate': issueDate,
  'expiryDate': expiryDate,
};

void main() {
  test('fromMap accepts Timestamp issue and expiry dates', () {
    final doc = VehicleDocument.fromMap(
      '2774dff0-e20d-4ce0-b6f5-0880ba68bd89',
      _doc(
        issueDate: Timestamp.fromDate(DateTime.utc(2026, 10, 1, 18, 30)),
        expiryDate: Timestamp.fromDate(DateTime.utc(2026, 10, 4, 18, 30)),
      ),
    );

    expect(doc.type, DocumentType.puc);
    expect(doc.number, 'T315PUC20261002A1');
    expect(doc.issueDate.toUtc(), DateTime.utc(2026, 10, 1, 18, 30));
    expect(doc.expiryDate.toUtc(), DateTime.utc(2026, 10, 4, 18, 30));
  });

  test('fromMap still accepts DateTime and ISO-string dates', () {
    final fromDateTimes = VehicleDocument.fromMap(
      'd1',
      _doc(
        issueDate: DateTime(2026, 1, 10),
        expiryDate: DateTime(2026, 7, 10),
      ),
    );
    expect(fromDateTimes.issueDate, DateTime(2026, 1, 10));

    final fromStrings = VehicleDocument.fromMap(
      'd2',
      _doc(
        issueDate: '2026-01-10T00:00:00.000',
        expiryDate: '2026-07-10T00:00:00.000',
      ),
    );
    expect(fromStrings.expiryDate, DateTime(2026, 7, 10));
  });

  test('fromMap still rejects missing and non-date values', () {
    expect(
      () => VehicleDocument.fromMap('d3', _doc(
        issueDate: 'not-a-date',
        expiryDate: Timestamp.fromDate(DateTime.utc(2026, 7, 10)),
      )),
      throwsFormatException,
    );
    expect(
      () => VehicleDocument.fromMap('d4', {
        'docType': 'puc',
        'docNumber': 'X',
        'expiryDate': Timestamp.fromDate(DateTime.utc(2026, 7, 10)),
      }),
      throwsFormatException,
    );
  });

  test('asDocumentDate unwraps Timestamp via the shared reader', () {
    final stamp = Timestamp.fromDate(DateTime.utc(2026, 10, 4, 18, 30));
    expect(asDocumentDate(stamp)?.toUtc(), DateTime.utc(2026, 10, 4, 18, 30));
    expect(asDocumentDate(DateTime(2026, 1, 10)), DateTime(2026, 1, 10));
    expect(asDocumentDate(12345), isNull);
    expect(asDocumentDate(null), isNull);
  });
}
