// T-206 — per-photo-type field parser.
//
// Pure Dart: takes engine-agnostic RecognizedText (never ML Kit) and produces
// FuelOcrSuggestions. A photo is parsed ONLY by the parser for its selected
// type (D206-48). Each type extracts only the fields that photo can carry:
//   receipt   -> litres, cost, date, explicit price/L   (D206-12)
//   pumpMeter -> litres (volume), price/L, cost (D206-13)
//   odometer  -> odometer reading, fuel gauge   (D206-14/15)
//
// Every extracted value passes the confidence gate (D206-4), OCR character
// correction (D206-10), unit/number normalization (D206-18), and the
// impossible-value gate (D206-25) before it becomes a suggestion.
//
// When a photo offers SEVERAL valid candidates for one field, the strongest
// wins rather than the first one encountered (D206-11) — see [_better].

import 'ocr_normalization.dart';
import 'ocr_suggestions.dart';
import 'recognized_text.dart';

// Contextual labels (D206-11) — lowercase, matched as substrings, and ordered
// MOST SPECIFIC FIRST: the list position doubles as the label's specificity
// rank (see [_labelRank]). Kept deliberately small; add terms only when a real
// pump/receipt proves them.
const List<String> _litreLabels = [
  'litre', 'liter', 'ltr', 'volume', 'vol', 'qty', 'quantity',
];
const List<String> _costLabels = [
  'total', 'amount', 'sale', 'net', 'payable', 'paid', 'grand', 'cost',
];
// On a pump, a line naming the rate ("PRICE/L", "RATE", bare "PRICE") is the
// price per litre. 'price' lives ONLY here and is only consulted for pump
// photos, so it can't steal a receipt's "Total Price". A receipt's explicit
// rate is handled by [_receiptPricePerLitreLabels] below (D206-12).
const List<String> _pricePerLitreLabels = [
  'price/l', 'price /l', 'per litre', 'per liter', 'rate', '/ltr', '₹/l',
  'rs/l', 'price',
];
// A receipt may carry an EXPLICIT rate field ("Rate (Rs/L)", "Price/L",
// "Rate per litre", "Rs/L"). This list is the pump rate list MINUS a bare
// 'price': on a receipt "Total Price" is the TOTAL, so only an explicit
// per-litre label may yield a receipt price/L (D206-12). A rate is read
// directly from the label — it is never inferred from cost / litres.
const List<String> _receiptPricePerLitreLabels = [
  'price/l', 'price /l', 'per litre', 'per liter', 'rate', '/ltr', '₹/l',
  'rs/l',
];
const List<String> _odometerLabels = ['odometer', 'odo', 'kms', 'km'];

/// Parses recognized text from a single photo into structured suggestions.
class FuelOcrParser {
  const FuelOcrParser();

  /// Dispatch to the parser for the photo's [type] only (D206-48).
  FuelOcrSuggestions parse(RecognizedText text, FuelPhotoType type) =>
      switch (type) {
        FuelPhotoType.receipt => _parseReceipt(text),
        FuelPhotoType.pumpMeter => _parsePump(text),
        FuelPhotoType.odometer => _parseOdometer(text),
      };

  FuelOcrSuggestions _parseReceipt(RecognizedText text) {
    _Candidate<double>? litres;
    _Candidate<double>? cost;
    _Candidate<double>? pricePerLitre;
    _Candidate<DateTime>? date;

    for (final line in text.lines) {
      if (!isConfidenceEligible(line.confidence)) continue;
      final lower = line.text.toLowerCase();

      // Date is independent of the amount labels (D206-7): a date line has no
      // litre/cost keyword, so it never collides with them.
      final d = parseOcrDate(line.text);
      if (d != null) {
        date = _better(date, _unlabelled(d, line, FuelPhotoType.receipt));
      }

      // Precedence per line, most specific first. An explicit rate ("Rate
      // (Rs/L) 110.89", "Price/L 100") is price/L and must not become a volume
      // just because its line also says "litre" (D206-12).
      if (_hasAny(lower, _receiptPricePerLitreLabels)) {
        pricePerLitre = _better(
          pricePerLitre,
          _number(line, _receiptPricePerLitreLabels, FuelPhotoType.receipt,
              isPlausiblePricePerLitre),
        );
      } else if (_hasAny(lower, _litreLabels)) {
        litres = _better(
          litres,
          _number(line, _litreLabels, FuelPhotoType.receipt, isPlausibleLitres),
        );
      } else if (_hasAny(lower, _costLabels)) {
        cost = _better(
          cost,
          _number(line, _costLabels, FuelPhotoType.receipt, isPlausibleCost),
        );
      }
    }

    return FuelOcrSuggestions(
      litres: litres?.field,
      cost: cost?.field,
      pricePerLitre: pricePerLitre?.field,
      date: date?.field,
      rawTextByType: {FuelPhotoType.receipt: text.fullText},
    );
  }

  FuelOcrSuggestions _parsePump(RecognizedText text) {
    _Candidate<double>? litres;
    _Candidate<double>? pricePerLitre;
    _Candidate<double>? cost;

    for (final line in text.lines) {
      if (!isConfidenceEligible(line.confidence)) continue;
      final lower = line.text.toLowerCase();

      // Precedence per line, most specific first, so "PRICE PER LITRE 100"
      // becomes price/L (it also contains 'litre') and never volume.
      if (_hasAny(lower, _pricePerLitreLabels)) {
        pricePerLitre = _better(
          pricePerLitre,
          _number(line, _pricePerLitreLabels, FuelPhotoType.pumpMeter,
              isPlausiblePricePerLitre),
        );
      } else if (_hasAny(lower, _costLabels)) {
        cost = _better(
          cost,
          _number(line, _costLabels, FuelPhotoType.pumpMeter, isPlausibleCost),
        );
      } else if (_hasAny(lower, _litreLabels)) {
        litres = _better(
          litres,
          _number(
              line, _litreLabels, FuelPhotoType.pumpMeter, isPlausibleLitres),
        );
      }
    }

    return FuelOcrSuggestions(
      litres: litres?.field,
      pricePerLitre: pricePerLitre?.field,
      cost: cost?.field,
      rawTextByType: {FuelPhotoType.pumpMeter: text.fullText},
    );
  }

  FuelOcrSuggestions _parseOdometer(RecognizedText text) {
    _Candidate<int>? odometerKm;
    _Candidate<FuelGaugeLevel>? gauge;

    for (final line in text.lines) {
      if (!isConfidenceEligible(line.confidence)) continue;
      final lower = line.text.toLowerCase();

      final level = _detectGauge(lower);
      if (level != null) {
        gauge = _better(
          gauge,
          _unlabelled(level, line, FuelPhotoType.odometer),
        );
      }

      if (_hasAny(lower, _odometerLabels)) {
        // Odometer reads as "ODO 12450" or "12450 km" — try after the label
        // first, else fall back to the line's number (D206-14).
        final parsed = extractNumber(_afterLabel(line.text, _odometerLabels)) ??
            extractNumber(line.text);
        if (parsed != null) {
          final km = parsed.value.round();
          if (isPlausibleOdometer(km)) {
            odometerKm = _better(
              odometerKm,
              _Candidate(
                FieldSuggestion(
                  value: km,
                  confidence: line.confidence,
                  source: FuelPhotoType.odometer,
                  wasAutoCorrected: parsed.wasAutoCorrected,
                ),
                _labelRank(lower, _odometerLabels),
              ),
            );
          }
        }
      }
    }

    final level = gauge?.field;
    return FuelOcrSuggestions(
      odometerKm: odometerKm?.field,
      fuelGauge: level,
      // Tank-full is only a hint; the rider confirms isFullTank (D206-15).
      tankFullSuggestion:
          level == null ? null : level.value == FuelGaugeLevel.full,
      rawTextByType: {FuelPhotoType.odometer: text.fullText},
    );
  }

  /// Extract the first number after the matched label, gated by [plausible].
  /// Falls back to the line's number when nothing follows the label, so both
  /// "Litres 32.50" and "32.50 Litres" resolve.
  _Candidate<double>? _number(
    RecognizedLine line,
    List<String> labels,
    FuelPhotoType source,
    bool Function(double) plausible,
  ) {
    final parsed = extractNumber(_afterLabel(line.text, labels)) ??
        extractNumber(line.text);
    if (parsed == null || !plausible(parsed.value)) return null;
    return _Candidate(
      FieldSuggestion(
        value: parsed.value,
        confidence: line.confidence,
        source: source,
        wasAutoCorrected: parsed.wasAutoCorrected,
      ),
      _labelRank(line.text.toLowerCase(), labels),
    );
  }
}

/// A field reading plus how specific the label that produced it was. Private to
/// the parser: [labelRank] is a selection input only and never leaks into the
/// public suggestion contract.
class _Candidate<T> {
  const _Candidate(this.field, this.labelRank);
  final FieldSuggestion<T> field;

  /// Index of the matched label in its list; lower means more specific.
  final int labelRank;
}

/// A candidate for a field that has no label list to rank (a date, a gauge
/// reading): rank 0, so selection falls to confidence alone.
_Candidate<T> _unlabelled<T>(T value, RecognizedLine line, FuelPhotoType src) =>
    _Candidate(
      FieldSuggestion(value: value, confidence: line.confidence, source: src),
      0,
    );

/// Keep the stronger of two candidates for the SAME field (D206-11).
///
/// A higher reported confidence wins; on an equal (or equally unknown) signal
/// the more specific label wins. Only when nothing beats the incumbent is it
/// kept — so a weak or vaguely-labelled early line no longer locks a field just
/// by appearing first, which is what the old `??=` / `== null` guards did.
_Candidate<T>? _better<T>(_Candidate<T>? current, _Candidate<T>? candidate) {
  if (candidate == null) return current;
  if (current == null) return candidate;
  final theirs = candidate.field.confidence;
  final ours = current.field.confidence;
  if (isStrongerConfidence(theirs, ours)) return candidate;
  if (isStrongerConfidence(ours, theirs)) return current;
  return candidate.labelRank < current.labelRank ? candidate : current;
}

bool _hasAny(String lower, List<String> labels) =>
    labels.any((label) => lower.contains(label));

/// Specificity of the best label present in [lower]: the index of the first
/// label in [labels] that appears, or the list length when none does. Labels
/// are ordered most-specific-first, so a lower rank is a better-labelled read.
int _labelRank(String lower, List<String> labels) {
  for (var i = 0; i < labels.length; i++) {
    if (lower.contains(labels[i])) return i;
  }
  return labels.length;
}

/// Substring after the earliest-occurring label, so the number that follows
/// the label is the one parsed (e.g. "Amount 3250 on 10/09" -> "3250 on ...").
String _afterLabel(String text, List<String> labels) {
  final lower = text.toLowerCase();
  var start = -1;
  var end = 0;
  for (final label in labels) {
    final i = lower.indexOf(label);
    if (i >= 0 && (start == -1 || i < start)) {
      start = i;
      end = i + label.length;
    }
  }
  return start == -1 ? text : text.substring(end);
}

/// Coarse fuel-gauge read (D206-15/20): percentages snap to the nearest
/// 0/25/50/75/100 bucket; fractions and F/E markers map directly. No false
/// precision.
FuelGaugeLevel? _detectGauge(String lower) {
  final pct = RegExp(r'(\d{1,3})\s*%').firstMatch(lower);
  if (pct != null) return _snapGauge(int.parse(pct.group(1)!));
  if (lower.contains('3/4')) return FuelGaugeLevel.threeQuarter;
  if (lower.contains('1/2')) return FuelGaugeLevel.half;
  if (lower.contains('1/4')) return FuelGaugeLevel.quarter;
  if (RegExp(r'\bfull\b').hasMatch(lower)) return FuelGaugeLevel.full;
  if (RegExp(r'\bempty\b').hasMatch(lower)) return FuelGaugeLevel.empty;
  if (RegExp(r'\bhalf\b').hasMatch(lower)) return FuelGaugeLevel.half;
  if (RegExp(r'\bf\b').hasMatch(lower)) return FuelGaugeLevel.full;
  if (RegExp(r'\be\b').hasMatch(lower)) return FuelGaugeLevel.empty;
  return null;
}

FuelGaugeLevel _snapGauge(int percent) {
  const steps = [
    (0, FuelGaugeLevel.empty),
    (25, FuelGaugeLevel.quarter),
    (50, FuelGaugeLevel.half),
    (75, FuelGaugeLevel.threeQuarter),
    (100, FuelGaugeLevel.full),
  ];
  var best = steps.first;
  for (final step in steps) {
    if ((percent - step.$1).abs() < (percent - best.$1).abs()) best = step;
  }
  return best.$2;
}
