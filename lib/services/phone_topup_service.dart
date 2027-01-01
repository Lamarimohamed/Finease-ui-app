/// Algerian mobile operators detected from local prefixes 06 / 07 / 05.
enum MobileOperator { mobilis, djezzy, ooredoo }

extension MobileOperatorX on MobileOperator {
  String get displayName {
    switch (this) {
      case MobileOperator.mobilis:
        return 'Mobilis';
      case MobileOperator.djezzy:
        return 'Djezzy';
      case MobileOperator.ooredoo:
        return 'Ooredoo';
    }
  }

  String get prefixHint {
    switch (this) {
      case MobileOperator.mobilis:
        return '06';
      case MobileOperator.djezzy:
        return '07';
      case MobileOperator.ooredoo:
        return '05';
    }
  }
}

/// Abstraction for Algerian prepaid mobile top-up providers.
abstract class PhoneTopUpService {
  bool get isDemo;

  Future<bool> topUp({
    required MobileOperator operator,
    required String localPhone10,
    required int amountCentimes,
    required String idempotencyKey,
  });

  /// Normalizes Algerian mobile inputs (`+213 661...`, `00213 770...`, `0550...`)
  /// into local 10-digit form (`0661...`, `0770...`, `0550...`).
  static String normalizeLocalMobile(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00213')) {
      digits = '0${digits.substring(5)}';
    } else if (digits.startsWith('213') && digits.length >= 11) {
      digits = '0${digits.substring(3)}';
    } else if (RegExp(r'^[567]\d{8}$').hasMatch(digits)) {
      digits = '0$digits';
    }
    return digits;
  }

  /// Auto-detects Mobilis (`06`), Djezzy (`07`), or Ooredoo (`05`) as soon as
  /// the prefix is typed.
  static MobileOperator? detectOperator(String raw) {
    final local = normalizeLocalMobile(raw);
    if (local.startsWith('06')) return MobileOperator.mobilis;
    if (local.startsWith('07')) return MobileOperator.djezzy;
    if (local.startsWith('05')) return MobileOperator.ooredoo;
    return null;
  }

  /// Returns `true` when [raw] is a valid 10-digit Algerian mobile number (`05/06/07`).
  static bool isValidMobile(String raw) {
    final local = normalizeLocalMobile(raw);
    return RegExp(r'^0[567]\d{8}$').hasMatch(local);
  }
}

/// On-device DEMO mobile top-up provider (no real recharge executed).
class MockPhoneTopUpService implements PhoneTopUpService {
  final bool simulateFailure;

  const MockPhoneTopUpService({this.simulateFailure = false});

  @override
  bool get isDemo => true;

  @override
  Future<bool> topUp({
    required MobileOperator operator,
    required String localPhone10,
    required int amountCentimes,
    required String idempotencyKey,
  }) async {
    if (!PhoneTopUpService.isValidMobile(localPhone10) || amountCentimes <= 0) {
      return false;
    }
    return !simulateFailure;
  }
}
