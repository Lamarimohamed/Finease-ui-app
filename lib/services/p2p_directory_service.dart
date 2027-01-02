import '../core/money/money.dart';
import '../data/models.dart';
import 'otp_service.dart';

/// Parsed FinEase QR code payload supporting both P2P Receive QRs and Merchant QRs.
class FineaseQrPayload {
  final String kind; // 'p2p' | 'merchant'
  final String identifier; // account number, phone, or merchant ID
  final String displayName;
  final String? phone;
  final int? amountCentimes;
  final String? currency;

  const FineaseQrPayload({
    required this.kind,
    required this.identifier,
    required this.displayName,
    this.phone,
    this.amountCentimes,
    this.currency,
  });

  bool get isDynamic => amountCentimes != null && amountCentimes! > 0;

  /// Encodes payload as a compact `finease://pay?...` URI for QR rendering.
  String encode() {
    final params = <String, String>{
      'type': kind,
      'id': identifier,
      'name': displayName,
      if (phone != null && phone!.isNotEmpty) 'phone': phone!,
      if (amountCentimes != null && amountCentimes! > 0)
        'amt': amountCentimes.toString(),
      if (currency != null && currency!.isNotEmpty) 'cur': currency!,
    };
    return Uri(scheme: 'finease', host: 'pay', queryParameters: params)
        .toString();
  }

  /// Parses a scanned `finease://pay?...` URI or returns `null` if unrecognized.
  static FineaseQrPayload? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'finease' || uri.host != 'pay') {
      return null;
    }
    final q = uri.queryParameters;
    final kind = q['type'] ?? 'p2p';
    final id = (q['id'] ?? '').trim();
    final name = (q['name'] ?? '').trim();
    if (id.isEmpty || name.isEmpty) return null;

    int? amt;
    if (q['amt'] != null && q['amt']!.isNotEmpty) {
      amt = int.tryParse(q['amt']!);
      amt ??= Money.parseToCentimes(q['amt']!);
    }
    return FineaseQrPayload(
      kind: kind,
      identifier: id,
      displayName: name,
      phone: q['phone'],
      amountCentimes: amt != null && amt > 0 ? amt : null,
      currency: q['cur'],
    );
  }
}

/// Verified recipient identity returned before transfer confirmation.
class RecipientLookupResult {
  final String fullName;
  final String accountNumber;
  final String? phone;
  final String bank;
  final int? requestedAmountCentimes;
  final String? requestedCurrency;

  const RecipientLookupResult({
    required this.fullName,
    required this.accountNumber,
    this.phone,
    this.bank = 'Finease Demo',
    this.requestedAmountCentimes,
    this.requestedCurrency,
  });
}

/// Directory lookup abstraction to resolve a recipient's verified full name
/// from a phone number, account number, or FinEase QR payload BEFORE transfer confirmation.
abstract class P2pDirectoryService {
  bool get isDemo;

  Future<RecipientLookupResult?> lookup({
    required String query,
    required List<UserProfile> registeredUsers,
    required List<Contact> contacts,
  });
}

/// On-device DEMO P2P recipient directory.
class MockP2pDirectoryService implements P2pDirectoryService {
  static const List<RecipientLookupResult> _demoDirectory = [
    RecipientLookupResult(
      fullName: 'Yasmine Mansouri',
      accountNumber: '160098765432',
      phone: '+213661102030',
      bank: 'Finease Demo',
    ),
    RecipientLookupResult(
      fullName: 'Karim Haddad',
      accountNumber: '160045678901',
      phone: '+213550887766',
      bank: 'Finease Demo',
    ),
    RecipientLookupResult(
      fullName: 'Amine Boudiaf',
      accountNumber: '160011223344',
      phone: '+213770334455',
      bank: 'Finease Demo',
    ),
    RecipientLookupResult(
      fullName: 'Meriem Benali',
      accountNumber: '160055443322',
      phone: '+213555998877',
      bank: 'Finease Demo',
    ),
  ];

  const MockP2pDirectoryService();

  @override
  bool get isDemo => true;

  @override
  Future<RecipientLookupResult?> lookup({
    required String query,
    required List<UserProfile> registeredUsers,
    required List<Contact> contacts,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;

    // 1. FinEase QR payload
    final qr = FineaseQrPayload.tryParse(trimmed);
    if (qr != null && qr.kind == 'p2p') {
      return RecipientLookupResult(
        fullName: qr.displayName,
        accountNumber: qr.identifier,
        phone: qr.phone,
        requestedAmountCentimes: qr.amountCentimes,
        requestedCurrency: qr.currency,
      );
    }

    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    final normalizedPhone =
        OtpService.isValidPhone(trimmed) ? OtpService.normalizePhone(trimmed) : '';

    // 2. Registered FinEase users
    for (final u in registeredUsers) {
      final uAccDigits = u.accountNumber.replaceAll(RegExp(r'\D'), '');
      final uPhone = OtpService.normalizePhone(u.phone);
      if ((digits.length >= 6 && uAccDigits == digits) ||
          (normalizedPhone.isNotEmpty && uPhone == normalizedPhone)) {
        return RecipientLookupResult(
          fullName: u.fullName,
          accountNumber: u.accountNumber,
          phone: u.phone,
          bank: 'Finease Demo',
        );
      }
    }

    // 3. Saved contacts
    for (final c in contacts) {
      final cDigits = c.accountNumber.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 6 && cDigits == digits) {
        return RecipientLookupResult(
          fullName: c.name,
          accountNumber: c.accountNumber,
          bank: c.bank ?? 'Finease Demo',
        );
      }
    }

    // 4. Built-in Algerian demo directory
    for (final entry in _demoDirectory) {
      if ((digits.length >= 6 && entry.accountNumber == digits) ||
          (normalizedPhone.isNotEmpty && entry.phone == normalizedPhone)) {
        return entry;
      }
    }

    return null;
  }
}
