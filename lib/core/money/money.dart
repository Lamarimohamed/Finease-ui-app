import 'package:intl/intl.dart';

import '../../data/models.dart';

/// Pure integer minor-unit (centime) arithmetic & formatting utilities.
///
/// Every monetary amount in FinEase is stored and computed as integer centimes
/// (`1 major unit = 100 centimes`), avoiding floating-point rounding drift.
class Money {
  Money._();

  static const int centimesPerUnit = 100;

  /// Converts a legacy numeric major-unit value (e.g. `12.34`) to integer centimes (`1234`).
  static int fromLegacyMajor(num major) => (major * centimesPerUnit).round();

  /// Parses a user-entered decimal string directly into integer centimes without
  /// intermediate floating-point arithmetic.
  ///
  /// Returns `null` if [raw] is empty, negative, or not a valid monetary number.
  static int? parseToCentimes(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '');
    if (cleaned.isEmpty) return null;

    // Normalize decimal separator: allow either "." or "," as decimal separator,
    // while stripping thousands commas like "1,250.50".
    String normalized = cleaned;
    final hasDot = normalized.contains('.');
    final hasComma = normalized.contains(',');
    if (hasDot && hasComma) {
      // Treat commas as thousands separators: "1,250.50" -> "1250.50"
      normalized = normalized.replaceAll(',', '');
    } else if (hasComma) {
      // Single comma with <=2 trailing digits -> decimal separator ("12,50" -> "12.50")
      final parts = normalized.split(',');
      if (parts.length == 2 && parts[1].length <= 2) {
        normalized = '${parts[0]}.${parts[1]}';
      } else {
        normalized = normalized.replaceAll(',', '');
      }
    }

    final match = RegExp(r'^(\d+)(?:\.(\d{0,2}))?$').firstMatch(normalized);
    if (match == null) return null;

    final whole = int.tryParse(match.group(1)!);
    if (whole == null) return null;

    final fracStr = (match.group(2) ?? '').padRight(2, '0');
    final frac = int.tryParse(fracStr) ?? 0;
    return whole * centimesPerUnit + frac;
  }

  /// Exact integer FX conversion using micro-rates (`1 USD = usdRateMicros[code] / 1_000_000`).
  ///
  /// Uses integer arithmetic with half-up rounding (`+ denom ~/ 2`).
  static int convertCentimes({
    required int amountCentimes,
    required String fromCode,
    required String toCode,
  }) {
    if (amountCentimes <= 0) return 0;
    if (fromCode == toCode) return amountCentimes;
    final fromMicros = Currency.usdRateMicros[fromCode] ?? 1000000;
    final toMicros = Currency.usdRateMicros[toCode] ?? 1000000;
    // amountCentimes * toMicros / fromMicros (rounded half-up)
    final numerator = BigInt.from(amountCentimes) * BigInt.from(toMicros);
    final denominator = BigInt.from(fromMicros);
    final rounded = (numerator + (denominator >> 1)) ~/ denominator;
    return rounded.toInt();
  }

  /// Formats integer centimes for display with currency symbol (e.g. `$2,450.00`).
  static String format(
    int centimes,
    Currency currency, {
    bool signed = false,
    bool compactWhole = false,
  }) {
    final isNeg = centimes < 0;
    final abs = centimes.abs();
    final whole = abs ~/ centimesPerUnit;
    final frac = abs % centimesPerUnit;

    final wholeFormatted = NumberFormat('#,##0', 'en_US').format(whole);
    final numberPart = (compactWhole && frac == 0)
        ? wholeFormatted
        : '$wholeFormatted.${frac.toString().padLeft(2, '0')}';

    final prefix = signed
        ? (isNeg ? '-' : '+')
        : (isNeg ? '-' : '');
    return '$prefix${currency.symbol}$numberPart';
  }

  /// Formats integer centimes as a plain editable decimal string (e.g. `2450.00`).
  static String formatEditable(int centimes, {bool trimZeroCents = false}) {
    final abs = centimes.abs();
    final whole = abs ~/ centimesPerUnit;
    final frac = abs % centimesPerUnit;
    if (trimZeroCents && frac == 0) return '$whole';
    return '$whole.${frac.toString().padLeft(2, '0')}';
  }

  /// Formats integer centimes without symbol, using thousands separators.
  static String formatPlain(int centimes, {bool compactWhole = false}) {
    final isNeg = centimes < 0;
    final abs = centimes.abs();
    final whole = abs ~/ centimesPerUnit;
    final frac = abs % centimesPerUnit;
    final wholeStr = NumberFormat('#,##0', 'en_US').format(whole);
    final body = (compactWhole && frac == 0)
        ? wholeStr
        : '$wholeStr.${frac.toString().padLeft(2, '0')}';
    return isNeg ? '-$body' : body;
  }

  /// Major-unit double strictly for chart axes / sliders — never for storage or math.
  static double toDisplayDouble(int centimes) => centimes / centimesPerUnit;
}
