import '../data/models.dart';

/// Result of a simulated contactless tap-to-pay terminal authorization.
class ContactlessAuthResult {
  final bool approved;
  final String? authCode;
  final String? declineReason;

  const ContactlessAuthResult({
    required this.approved,
    this.authCode,
    this.declineReason,
  });
}

/// Abstract contactless tap-to-pay interface.
///
/// NOTE: Simulated / Demo only — NO real NFC Host Card Emulation (HCE) is used.
abstract class ContactlessService {
  bool get isDemo;

  Future<ContactlessAuthResult> authorizeTap({
    required PaymentCard card,
    required String terminalName,
    required int amountCentimes,
    required String currency,
    required int perTapLimitCentimes,
    required int pinRequiredAboveCentimes,
    required bool pinOrBiometricVerified,
    required String idempotencyKey,
    bool simulateFailure = false,
  });
}

/// Mock contactless terminal simulator enforcing card status, contactless flag,
/// per-tap limit, and PIN/biometric threshold rules.
class MockContactlessService implements ContactlessService {
  const MockContactlessService();

  @override
  bool get isDemo => true;

  @override
  Future<ContactlessAuthResult> authorizeTap({
    required PaymentCard card,
    required String terminalName,
    required int amountCentimes,
    required String currency,
    required int perTapLimitCentimes,
    required int pinRequiredAboveCentimes,
    required bool pinOrBiometricVerified,
    required String idempotencyKey,
    bool simulateFailure = false,
  }) async {
    if (amountCentimes <= 0) {
      return const ContactlessAuthResult(
        approved: false,
        declineReason: 'invalid_amount',
      );
    }
    if (!card.isUsable) {
      return const ContactlessAuthResult(
        approved: false,
        declineReason: 'card_inactive',
      );
    }
    if (!card.contactless) {
      return const ContactlessAuthResult(
        approved: false,
        declineReason: 'contactless_disabled',
      );
    }
    if (amountCentimes > perTapLimitCentimes) {
      return const ContactlessAuthResult(
        approved: false,
        declineReason: 'exceeds_per_tap_limit',
      );
    }
    if (amountCentimes > pinRequiredAboveCentimes && !pinOrBiometricVerified) {
      return const ContactlessAuthResult(
        approved: false,
        declineReason: 'pin_required',
      );
    }
    if (simulateFailure) {
      return const ContactlessAuthResult(
        approved: false,
        declineReason: 'terminal_declined_demo',
      );
    }
    final suffix = idempotencyKey.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final code = suffix.length >= 6
        ? suffix.substring(0, 6).toUpperCase()
        : 'DEMO01';
    return ContactlessAuthResult(
      approved: true,
      authCode: 'NFC-$code',
    );
  }
}
