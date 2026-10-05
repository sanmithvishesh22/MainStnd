// T-311 — vehicle document domain model.
//
// Insurance, pollution-certificate (PUC), and registration documents a
// rider enters manually. Numbers are stored character-for-character —
// spaces, hyphens, and case preserved — because Indian document
// numbering is not uniform enough to validate safely, and a false
// rejection is worse than a stored oddity. The single validated rule:
// expiry must be after issue. Everything else about the number is
// accepted, including the empty-adjacent oddities a transcription may
// hold (non-empty is still required: a document with no number at all
// is not a document).
//
// Expiry state is pure computation on stored dates ([daysUntilExpiry],
// [isExpired], [isExpiringWithin]) so T-315 can consume deterministic
// values without scheduling anything here.

import '../../../../core/firestore/timestamps.dart';

/// Document types, stored as these exact slugs.
enum DocumentType {
  insurance('insurance', 'Insurance'),
  puc('puc', 'Pollution Certificate (PUC)'),
  registration('registration', 'Registration');

  const DocumentType(this.slug, this.label);

  final String slug;
  final String label;

  static DocumentType? fromSlug(String slug) {
    for (final type in DocumentType.values) {
      if (type.slug == slug) return type;
    }
    return null;
  }
}

class VehicleDocument {
  const VehicleDocument({
    required this.id,
    required this.type,
    required this.number,
    required this.issueDate,
    required this.expiryDate,
    this.claimNumber,
    this.issuer,
    this.photoUrls = const [],
  });

  final String id;
  final DocumentType type;

  /// Document number, exactly as entered. Never normalized.
  final String number;

  final DateTime issueDate;
  final DateTime expiryDate;

  /// Insurance claim number. Required for insurance (enforced by the
  /// repository/UI, not the model — the model stays a plain carrier).
  final String? claimNumber;

  /// Insurer or authority, free text.
  final String? issuer;

  /// Photo references, newest last. Capture UI is out of scope;
  /// references round-trip opaquely.
  final List<String> photoUrls;

  /// Whole days from [now] until expiry. Negative when expired.
  int daysUntilExpiry(DateTime now) =>
      expiryDate.difference(now).inDays;

  /// True when [now] is past the expiry date.
  bool isExpired(DateTime now) => !expiryDate.isAfter(now);

  /// True when expiry falls within [lead] from [now] (inclusive) and
  /// has not already passed. Deterministic input for T-315 scheduling.
  bool isExpiringWithin(DateTime now, Duration lead) {
    if (isExpired(now)) return false;
    return expiryDate.difference(now) <= lead;
  }

  factory VehicleDocument.fromMap(String id, Map<String, dynamic> data) {
    final type = DocumentType.fromSlug(data['docType'] as String? ?? '');
    if (type == null) {
      throw FormatException(
        'document $id: unknown docType ${data['docType']}',
      );
    }
    final number = data['docNumber'] as String? ?? '';
    if (number.isEmpty) {
      throw FormatException('document $id: empty docNumber');
    }
    return VehicleDocument(
      id: id,
      type: type,
      number: number,
      issueDate: _reqDate(data['issueDate'], id),
      expiryDate: _reqDate(data['expiryDate'], id),
      claimNumber: data['claimNumber'] as String?,
      issuer: data['issuer'] as String?,
      photoUrls:
          (data['photoUrls'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
    );
  }

  static DateTime _reqDate(Object? value, String id) {
    final parsed = asDocumentDate(value);
    if (parsed == null) {
      throw FormatException('document $id: missing date');
    }
    return parsed;
  }

  /// Cloud Firestore field map. Dates ride as DateTime (the SDK writes
  /// real timestamps); strings ride exactly as entered.
  Map<String, dynamic> toFirestore() {
    return {
      'docType': type.slug,
      'docNumber': number,
      'issueDate': issueDate,
      'expiryDate': expiryDate,
      if (claimNumber != null) 'claimNumber': claimNumber,
      if (issuer != null) 'issuer': issuer,
      if (photoUrls.isNotEmpty) 'photoUrls': photoUrls,
    };
  }
}

/// Accepts Firestore Timestamps (the real pulled-document shape),
/// DateTime, and ISO-8601 strings; null otherwise. Timestamp
/// unwrapping rides the shared [asDateTime] helper — the same reader
/// fill-ups and service records use — so pulled documents parse
/// without a coordinator-side normalization step.
DateTime? asDocumentDate(Object? value) {
  if (value is String) return DateTime.tryParse(value);
  return asDateTime(value);
}
