// T-206 — pure OCR normalization: numbers, currency/units, OCR character
// corrections, dates, and impossible-value gates.
//
// Everything here is pure and deterministic — no Flutter, no ML Kit, no
// device — so it is fully unit-testable (D206-18/22/25 and the parser tests).

/// Letters commonly confused with digits by OCR, mapped to their digit
/// (D206-10/21). Applied only to a token already identified as numeric, never
/// to free words, so labels are never mangled into numbers.
const Map<String, String> _digitCorrections = {
  'O': '0', 'o': '0',
  'B': '8',
  'I': '1', 'l': '1', 'i': '1',
  'S': '5', 's': '5',
  'Z': '2', 'z': '2',
};

/// Clearly-impossible ceilings used only to reject OCR noise, NOT business
/// rules (D206-25). Kept generous so a real fill/odometer is never rejected:
/// a motorcycle tank is ~10–20 L, so 100 L is impossible OCR output; a real
/// odometer never reaches ten million km.
///
/// ponytail: fixed OCR-noise ceilings, revisit only if a legitimate value is
/// ever rejected in the field.
const double _kMaxPlausibleLitres = 100;
const int _kMaxPlausibleOdometer = 10000000;

/// Replace confusable letters with digits inside a numeric token
/// (e.g. "1O00" -> "1000", "12,45O" -> "12,450").
String applyDigitCorrections(String token) {
  final buffer = StringBuffer();
  for (final ch in token.split('')) {
    buffer.write(_digitCorrections[ch] ?? ch);
  }
  return buffer.toString();
}

/// The result of pulling a number out of text: its normalized [value] and
/// whether the OCR correction layer had to change a token to reach it.
class ParsedNumber {
  const ParsedNumber(this.value, {this.wasAutoCorrected = false});
  final double value;
  final bool wasAutoCorrected;
}

/// Find and normalize the first number-like token in [text], applying OCR
/// character correction. Returns null when there is no token containing at
/// least one real digit (so pure words like "OO" never become numbers).
///
/// Handles the D206-18 representations: "32,50 L", "₹3,250", "₹102.50/L",
/// "12,450 km", plus mixed "1,234.56" / "1.234,56".
ParsedNumber? extractNumber(String text) {
  // Require at least one real digit in the run (lookahead), then allow digits,
  // separators, and confusable letters.
  final match = RegExp(
    r'(?=[0-9.,OoBIilSsZz]*[0-9])[0-9OoBIilSsZz][0-9OoBIilSsZz.,]*',
  ).firstMatch(text);
  if (match == null) return null;

  var raw = match.group(0)!;
  // OCR sometimes inserts a space between the decimal separator and the
  // fractional digits ("00554. 45", "110. 89"). A token that ends on a
  // separator is extended over an immediately following (space/tab-separated)
  // digit run, so the fraction is normalized instead of silently dropped
  // (D206-18). Normal decimals and integers are untouched.
  if (raw.endsWith('.') || raw.endsWith(',')) {
    final fraction =
        RegExp(r'^[ \t]*\d+').firstMatch(text.substring(match.end));
    if (fraction != null) raw += fraction.group(0)!.trimLeft();
  }
  final corrected = applyDigitCorrections(raw);
  final value = normalizeNumber(corrected);
  if (value == null) return null;
  return ParsedNumber(value, wasAutoCorrected: corrected != raw);
}

/// Normalize a numeric string that may carry thousands/decimal separators in
/// either convention. Returns null if it does not parse.
///
/// Rules:
///  - both '.' and ',': the LAST one is the decimal separator.
///  - only ',': a single comma with exactly two trailing digits is a decimal
///    comma ("32,50" -> 32.50); otherwise commas are thousands ("12,450").
///  - only '.': a single dot is decimal ("102.50"); multiple dots are
///    thousands ("1.234.567").
double? normalizeNumber(String s) {
  var t = s.replaceAll(RegExp(r'[^0-9.,-]'), '');
  final negative = t.startsWith('-');
  t = t.replaceAll('-', '');
  if (t.isEmpty) return null;

  final hasDot = t.contains('.');
  final hasComma = t.contains(',');

  if (hasDot && hasComma) {
    if (t.lastIndexOf(',') > t.lastIndexOf('.')) {
      t = t.replaceAll('.', '').replaceAll(',', '.'); // 1.234,56 -> 1234.56
    } else {
      t = t.replaceAll(',', ''); // 1,234.56 -> 1234.56
    }
  } else if (hasComma) {
    final parts = t.split(',');
    if (parts.length == 2 && parts[1].length == 2) {
      t = '${parts[0]}.${parts[1]}'; // 32,50 -> 32.50
    } else {
      t = t.replaceAll(',', ''); // 12,450 / 1,234,567 -> thousands
    }
  } else if (hasDot) {
    if ('.'.allMatches(t).length > 1) {
      t = t.replaceAll('.', ''); // 1.234.567 -> thousands
    }
  }

  final value = double.tryParse(t);
  if (value == null) return null;
  return negative ? -value : value;
}

/// True when a recognized litres value is physically plausible for a fill-up
/// (D206-25: reject 0, reject 9999).
bool isPlausibleLitres(double v) => v > 0 && v <= _kMaxPlausibleLitres;

/// True when a recognized rupee cost is plausible (D206-25: reject 0). No
/// upper bound is imposed — "₹3,250" is a legitimate normalization target
/// (D206-18), so inventing a cost ceiling would reject real data.
bool isPlausibleCost(double v) => v > 0;

/// True when a recognized price-per-litre is plausible (D206-25: reject 0).
bool isPlausiblePricePerLitre(double v) => v > 0;

/// True when a recognized odometer reading is plausible (D206-25: reject
/// negative). The stricter "must not decrease vs the previous fill-up" rule is
/// enforced by the repository at save time (T-202), not here.
bool isPlausibleOdometer(int v) => v >= 0 && v <= _kMaxPlausibleOdometer;

const List<String> _monthNames = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun',
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

int? _monthFromName(String name) {
  final key = name.toLowerCase();
  for (var i = 0; i < _monthNames.length; i++) {
    if (key.startsWith(_monthNames[i])) return i + 1;
  }
  return null;
}

int _fourDigitYear(int y) => y < 100 ? 2000 + y : y;

/// Build a date only if it is real (rejects e.g. 31 Feb, which would otherwise
/// silently roll over into March).
DateTime? _validDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final d = DateTime(year, month, day);
  if (d.year != year || d.month != month || d.day != day) return null;
  return d;
}

/// Parse a date from OCR text into the app's DateTime, supporting the common
/// forms in D206-22: "10/09/2026", "10-09-26", "10 Sep 2026", plus ISO
/// "2026-09-10". Numeric day/month order is day-first (Indian convention).
/// Returns null when no valid date is found — never invents one (D206-9).
DateTime? parseOcrDate(String text) {
  // "10 Sep 2026" / "10 September 2026"
  final named =
      RegExp(r'\b(\d{1,2})\s+([A-Za-z]{3,9})\s+(\d{2,4})\b').firstMatch(text);
  if (named != null) {
    final day = int.parse(named.group(1)!);
    final month = _monthFromName(named.group(2)!);
    final year = _fourDigitYear(int.parse(named.group(3)!));
    if (month != null) {
      final d = _validDate(year, month, day);
      if (d != null) return d;
    }
  }

  // "10/09/2026", "10-09-26", "2026-09-10"
  final numeric =
      RegExp(r'\b(\d{1,4})[/-](\d{1,2})[/-](\d{2,4})\b').firstMatch(text);
  if (numeric != null) {
    final first = int.parse(numeric.group(1)!);
    final second = int.parse(numeric.group(2)!);
    final third = int.parse(numeric.group(3)!);
    if (numeric.group(1)!.length == 4) {
      return _validDate(first, second, third); // ISO YYYY-MM-DD
    }
    return _validDate(_fourDigitYear(third), second, first); // DD?MM?YY(YY)
  }

  return null;
}
