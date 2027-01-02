import 'package:uuid/uuid.dart';

import '../data/models.dart';

/// Result of tokenizing an external Edahabia, CIB, or Visa card.
///
/// SECURITY: Contains ONLY an opaque [token], sanitized 4-digit [last4], and
/// [expiry]. Full PAN and CVV are never retained or returned.
class TokenizedCardResult {
  final bool success;
  final String? token;
  final String? last4;
  final String? expiry;
  final CardNetwork? network;
  final String? bankName;
  final String? errorCode;

  const TokenizedCardResult({
    required this.success,
    this.token,
    this.last4,
    this.expiry,
    this.network,
    this.bankName,
    this.errorCode,
  });
}

/// Abstract card tokenization provider behind a clean Dart interface so a real
/// PCI-compliant PSP / SATIM / GIE Monétique tokenizer can replace the mock.
abstract class CardTokenizationService {
  bool get isDemo;

  Future<TokenizedCardResult> tokenize({
    required CardNetwork network,
    required String bankName,
    required String rawNumberOrLast4,
    required String expiry,
    String? cvv,
  });
}

/// Demo mock card tokenizer.
///
/// Validates card input format, discards raw card digits and CVV immediately,
/// and returns an opaque token + safe last 4 digits. Never logs card data.
class MockCardTokenizationService implements CardTokenizationService {
  static const _uuid = Uuid();
  final DateTime Function() _now;

  const MockCardTokenizationService({DateTime Function()? now})
      : _now = now ?? DateTime.now;

  @override
  bool get isDemo => true;

  static bool isValidExpiry(String expiry, {DateTime? now}) {
    final match = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(expiry.trim());
    if (match == null) return false;
    final month = int.tryParse(match.group(1)!) ?? 0;
    final year2 = int.tryParse(match.group(2)!) ?? 0;
    if (month < 1 || month > 12) return false;
    final ref = now ?? DateTime.now();
    final fullYear = 2000 + year2;
    if (fullYear < ref.year) return false;
    if (fullYear == ref.year && month < ref.month) return false;
    return true;
  }

  @override
  Future<TokenizedCardResult> tokenize({
    required CardNetwork network,
    required String bankName,
    required String rawNumberOrLast4,
    required String expiry,
    String? cvv,
  }) async {
    if (network == CardNetwork.finease) {
      return const TokenizedCardResult(
        success: false,
        errorCode: 'unsupported_network',
      );
    }
    final digits = rawNumberOrLast4.replaceAll(RegExp(r'[^0-9]'), '');
    // Accept either last 4 digits (demo quick entry) or full 16-19 digit PAN
    if (digits.length != 4 && (digits.length < 16 || digits.length > 19)) {
      return const TokenizedCardResult(
        success: false,
        errorCode: 'invalid_card_number',
      );
    }
    if (!isValidExpiry(expiry, now: _now())) {
      return const TokenizedCardResult(
        success: false,
        errorCode: 'invalid_expiry',
      );
    }
    if (cvv != null && cvv.trim().isNotEmpty) {
      final cvvDigits = cvv.replaceAll(RegExp(r'[^0-9]'), '');
      if (cvvDigits.length < 3 || cvvDigits.length > 4) {
        return const TokenizedCardResult(
          success: false,
          errorCode: 'invalid_cvv',
        );
      }
    }

    // Immediately discard full number & CVV; retain only safe last4 + opaque token
    final safeLast4 = PaymentCard.sanitizeLast4(digits);
    final prefix = switch (network) {
      CardNetwork.edahabia => 'tok_eda',
      CardNetwork.cib => 'tok_cib',
      CardNetwork.visa => 'tok_vis',
      CardNetwork.finease => 'tok_fin',
    };
    return TokenizedCardResult(
      success: true,
      token: '${prefix}_${_uuid.v4()}',
      last4: safeLast4,
      expiry: expiry.trim(),
      network: network,
      bankName: bankName.trim(),
    );
  }
}
