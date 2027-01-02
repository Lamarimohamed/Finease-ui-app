/// Algérie Télécom broadband bill types.
enum TelecomServiceType { adsl, fibre }

/// Fetched subscriber bill details for Algérie Télécom ADSL or Fibre.
class TelecomSubscriberInfo {
  final String lineNumber;
  final TelecomServiceType serviceType;
  final String subscriberName;
  final String planName;
  final int amountCentimes; // Always integer DZD centimes
  final String reference;

  const TelecomSubscriberInfo({
    required this.lineNumber,
    required this.serviceType,
    required this.subscriberName,
    required this.planName,
    required this.amountCentimes,
    required this.reference,
  });
}

/// Verified Algérie Poste CCP recipient details for a 20-digit RIP.
class CcpAccountInfo {
  final String rip20;
  final String holderName;
  final String wilaya;

  const CcpAccountInfo({
    required this.rip20,
    required this.holderName,
    required this.wilaya,
  });
}

/// Abstraction for Algerian utility bills (Algérie Télécom ADSL/Fibre) and
/// Algérie Poste CCP RIP transfers.
abstract class AlgeriaBillsService {
  bool get isDemo;

  Future<TelecomSubscriberInfo?> fetchTelecomBill({
    required TelecomServiceType serviceType,
    required String lineNumber,
  });

  Future<bool> payTelecomBill({
    required TelecomSubscriberInfo bill,
    required String idempotencyKey,
  });

  Future<CcpAccountInfo?> lookupCcpRip(String rawRip);

  Future<bool> sendCcpTransfer({
    required CcpAccountInfo recipient,
    required int amountCentimes,
    required String idempotencyKey,
  });

  static String cleanDigits(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  /// Validates a 20-digit Algérie Poste CCP RIP (starts with `00799999` or 20 digits).
  static bool isValidRip20(String raw) {
    final digits = cleanDigits(raw);
    return RegExp(r'^\d{20}$').hasMatch(digits);
  }

  /// Validates an Algerian fixed landline number (9 digits starting with 02/03/04).
  static bool isValidLandline(String raw) {
    final digits = cleanDigits(raw);
    return RegExp(r'^0[2-4]\d{7}$').hasMatch(digits);
  }
}

/// On-device DEMO provider for Algérie Télécom ADSL/Fibre & CCP RIP transfers.
class MockAlgeriaBillsService implements AlgeriaBillsService {
  final bool simulateFailure;

  const MockAlgeriaBillsService({this.simulateFailure = false});

  @override
  bool get isDemo => true;

  static const Map<String, String> _demoSubscribers = {
    '021456789': 'Mohamed Lamari',
    '023112233': 'Amina Benali',
    '031554433': 'Karim Haddad',
    '041778899': 'Yasmine Mansouri',
  };

  static const Map<String, CcpAccountInfo> _demoRipDirectory = {
    '00799999001234567890': CcpAccountInfo(
      rip20: '00799999001234567890',
      holderName: 'Yasmine Mansouri',
      wilaya: 'Algiers (16)',
    ),
    '00799999009876543210': CcpAccountInfo(
      rip20: '00799999009876543210',
      holderName: 'Karim Haddad',
      wilaya: 'Oran (31)',
    ),
  };

  @override
  Future<TelecomSubscriberInfo?> fetchTelecomBill({
    required TelecomServiceType serviceType,
    required String lineNumber,
  }) async {
    final digits = AlgeriaBillsService.cleanDigits(lineNumber);
    if (!AlgeriaBillsService.isValidLandline(digits)) return null;

    final name = _demoSubscribers[digits] ??
        'Subscriber ${digits.substring(digits.length - 4)} (Demo)';
    final isFibre = serviceType == TelecomServiceType.fibre;
    return TelecomSubscriberInfo(
      lineNumber: digits,
      serviceType: serviceType,
      subscriberName: name,
      planName: isFibre ? 'Idoom Fibre 100 Mbps (Demo)' : 'Idoom ADSL 20 Mbps (Demo)',
      amountCentimes: isFibre ? 260000 : 160000, // 2,600.00 DZD / 1,600.00 DZD
      reference: 'AT-${isFibre ? 'FIB' : 'ADSL'}-$digits',
    );
  }

  @override
  Future<bool> payTelecomBill({
    required TelecomSubscriberInfo bill,
    required String idempotencyKey,
  }) async {
    return !simulateFailure;
  }

  @override
  Future<CcpAccountInfo?> lookupCcpRip(String rawRip) async {
    final digits = AlgeriaBillsService.cleanDigits(rawRip);
    if (!AlgeriaBillsService.isValidRip20(digits)) return null;
    if (_demoRipDirectory.containsKey(digits)) {
      return _demoRipDirectory[digits];
    }
    return CcpAccountInfo(
      rip20: digits,
      holderName: 'CCP Holder ••••${digits.substring(16)} (Demo)',
      wilaya: 'Algeria',
    );
  }

  @override
  Future<bool> sendCcpTransfer({
    required CcpAccountInfo recipient,
    required int amountCentimes,
    required String idempotencyKey,
  }) async {
    if (amountCentimes <= 0) return false;
    return !simulateFailure;
  }
}
