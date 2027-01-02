import 'dart:math';

/// Represents an active SMS OTP challenge returned by [OtpService].
class OtpChallenge {
  final String challengeId;
  final String normalizedPhone;
  final DateTime expiresAt;

  /// Populated ONLY by [MockOtpService] in demo mode so users can test
  /// phone + OTP login without an external SMS gateway. Always `null` in production.
  final String? demoCode;

  const OtpChallenge({
    required this.challengeId,
    required this.normalizedPhone,
    required this.expiresAt,
    this.demoCode,
  });
}

/// Outcome of verifying an OTP code.
class OtpVerifyResult {
  final bool success;
  final String? errorCode; // 'invalid_code' | 'expired' | 'too_many_attempts' | 'not_found'

  const OtpVerifyResult({required this.success, this.errorCode});
}

/// Abstraction for SMS OTP delivery and verification.
///
/// Replace [MockOtpService] with a real SMS/Auth backend implementation
/// without touching UI or store logic.
abstract class OtpService {
  bool get isDemo;

  Future<OtpChallenge> sendOtp(String rawPhone);

  Future<OtpVerifyResult> verifyOtp({
    required String challengeId,
    required String code,
  });

  /// Normalizes Algerian and international phone numbers to E.164 format.
  ///
  /// Examples:
  /// - `0555 23 45 67` -> `+213555234567`
  /// - `00213 555 23 45 67` -> `+213555234567`
  /// - `+213 555 23 45 67` -> `+213555234567`
  static String normalizePhone(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('00')) {
      return '+${cleaned.substring(2)}';
    }
    if (cleaned.startsWith('+')) {
      return cleaned;
    }
    // Algerian local mobile/landline format: 05/06/07/02/03/04... (10 digits)
    if (RegExp(r'^0[2-7]\d{8}$').hasMatch(cleaned)) {
      return '+213${cleaned.substring(1)}';
    }
    // 9-digit Algerian local number without leading 0 (e.g. 555234567)
    if (RegExp(r'^[567]\d{8}$').hasMatch(cleaned)) {
      return '+213$cleaned';
    }
    return '+$cleaned';
  }

  /// Validates that [raw] normalizes to a plausible Algerian or E.164 phone number.
  static bool isValidPhone(String raw) {
    final normalized = normalizePhone(raw);
    if (normalized.startsWith('+213')) {
      return RegExp(r'^\+213[2-7]\d{8}$').hasMatch(normalized);
    }
    return RegExp(r'^\+\d{8,15}$').hasMatch(normalized);
  }
}

class _StoredChallenge {
  final String phone;
  final String code;
  final DateTime expiresAt;
  int attempts = 0;

  _StoredChallenge({
    required this.phone,
    required this.code,
    required this.expiresAt,
  });
}

/// On-device DEMO SMS OTP provider (no real SMS sent).
class MockOtpService implements OtpService {
  static const int maxAttempts = 3;
  static const Duration ttl = Duration(minutes: 2);

  final DateTime Function() _now;
  final String? fixedCodeForTesting;
  final Map<String, _StoredChallenge> _challenges = {};
  int _counter = 0;

  MockOtpService({
    DateTime Function()? now,
    this.fixedCodeForTesting,
  }) : _now = now ?? DateTime.now;

  @override
  bool get isDemo => true;

  @override
  Future<OtpChallenge> sendOtp(String rawPhone) async {
    final normalized = OtpService.normalizePhone(rawPhone);
    final rng = Random.secure();
    final code = fixedCodeForTesting ??
        List.generate(6, (_) => rng.nextInt(10)).join();
    final id = 'otp_demo_${++_counter}_${_now().millisecondsSinceEpoch}';
    final expiresAt = _now().add(ttl);
    _challenges[id] = _StoredChallenge(
      phone: normalized,
      code: code,
      expiresAt: expiresAt,
    );
    return OtpChallenge(
      challengeId: id,
      normalizedPhone: normalized,
      expiresAt: expiresAt,
      demoCode: code,
    );
  }

  @override
  Future<OtpVerifyResult> verifyOtp({
    required String challengeId,
    required String code,
  }) async {
    final stored = _challenges[challengeId];
    if (stored == null) {
      return const OtpVerifyResult(success: false, errorCode: 'not_found');
    }
    if (_now().isAfter(stored.expiresAt)) {
      _challenges.remove(challengeId);
      return const OtpVerifyResult(success: false, errorCode: 'expired');
    }
    if (stored.attempts >= maxAttempts) {
      _challenges.remove(challengeId);
      return const OtpVerifyResult(
        success: false,
        errorCode: 'too_many_attempts',
      );
    }

    final trimmed = code.trim();
    if (trimmed != stored.code) {
      stored.attempts++;
      if (stored.attempts >= maxAttempts) {
        _challenges.remove(challengeId);
        return const OtpVerifyResult(
          success: false,
          errorCode: 'too_many_attempts',
        );
      }
      return const OtpVerifyResult(success: false, errorCode: 'invalid_code');
    }

    _challenges.remove(challengeId);
    return const OtpVerifyResult(success: true);
  }
}
