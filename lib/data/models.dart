import 'dart:convert';

/// Supported currencies. Flags are bundled SVGs under assets/figma/common/.
class Currency {
  final String code;
  final String name;
  final String nameAr;
  final String symbol;
  final String flagAsset;

  const Currency(this.code, this.name, this.nameAr, this.symbol, this.flagAsset);

  String localizedName(bool isArabic) => isArabic ? nameAr : name;

  static const usd = Currency('USD', 'US Dollar', 'الدولار الأمريكي', '\$', 'assets/figma/common/flag_us.svg');
  static const eur = Currency('EUR', 'Euro', 'اليورو', '€', 'assets/figma/common/flag_eu.svg');
  static const dzd = Currency('DZD', 'Algerian Dinar', 'الدينار الجزائري', 'د.ج ', 'assets/figma/common/flag_dz.svg');
  static const gbp = Currency('GBP', 'British Pound', 'الجنيه الإسترليني', '£', 'assets/figma/common/flag_gb.svg');
  static const jpy = Currency('JPY', 'Japanese Yen', 'الين الياباني', '¥', 'assets/figma/common/flag_jp.svg');
  static const chf = Currency('CHF', 'Swiss Franc', 'الفرنك السويسري', 'CHF ', 'assets/figma/common/flag_ch.svg');
  static const cad = Currency('CAD', 'Canadian Dollar', 'الدولار الكندي', 'C\$', 'assets/figma/common/flag_ca.svg');

  static const all = [usd, eur, dzd, gbp, jpy, chf, cad];

  static Currency byCode(String code) =>
      all.firstWhere((c) => c.code == code, orElse: () => usd);

  /// Mock FX rates: 1 USD = rate[code].
  static const usdRates = <String, double>{
    'USD': 1.0,
    'EUR': 0.85,
    'DZD': 134.5,
    'GBP': 0.74,
    'JPY': 149.5,
    'CHF': 0.79,
    'CAD': 1.36,
  };

  static double rate(String from, String to) =>
      (usdRates[to] ?? 1) / (usdRates[from] ?? 1);
}

enum TxType { topUp, transferOut, transferIn, exchange, cardPayment }

enum TxCategory { transfers, topUps, exchange, shopping, food, transport, bills, other }

class AppTransaction {
  final String id;
  final TxType type;
  final TxCategory category;
  final String title;
  final String subtitle;

  /// Signed amount in [currency]: negative = money out.
  final double amount;
  final String currency;
  final DateTime date;
  final String? note;
  final String status; // 'completed' | 'pending' | 'failed'

  const AppTransaction({
    required this.id,
    required this.type,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.currency,
    required this.date,
    this.note,
    this.status = 'completed',
  });

  bool get isIncome => amount > 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'category': category.name,
        'title': title,
        'subtitle': subtitle,
        'amount': amount,
        'currency': currency,
        'date': date.toIso8601String(),
        'note': note,
        'status': status,
      };

  factory AppTransaction.fromJson(Map<String, dynamic> j) => AppTransaction(
        id: j['id'],
        type: TxType.values.byName(j['type']),
        category: TxCategory.values.byName(j['category'] ?? 'other'),
        title: j['title'],
        subtitle: j['subtitle'] ?? '',
        amount: (j['amount'] as num).toDouble(),
        currency: j['currency'],
        date: DateTime.parse(j['date']),
        note: j['note'],
        status: j['status'] ?? 'completed',
      );
}

class Contact {
  final String id;
  final String name;
  final String accountNumber;
  final String? bank;

  const Contact({required this.id, required this.name, required this.accountNumber, this.bank});

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'accountNumber': accountNumber, 'bank': bank};

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
      id: j['id'], name: j['name'], accountNumber: j['accountNumber'], bank: j['bank']);
}

enum CardKind { virtual, physical }

enum CardStatus { active, ordered, frozen }

class PaymentCard {
  final String id;
  final CardKind kind;
  final String holder;
  final String number; // 16 digits, no spaces
  final String expiry; // MM/YY
  final String cvv;
  final CardStatus status;
  final double monthlyLimit;
  final double spentThisMonth;
  final bool onlinePayments;
  final bool contactless;
  final bool atmWithdrawals;
  final String? deliveryAddress;

  const PaymentCard({
    required this.id,
    required this.kind,
    required this.holder,
    required this.number,
    required this.expiry,
    required this.cvv,
    this.status = CardStatus.active,
    this.monthlyLimit = 5000,
    this.spentThisMonth = 0,
    this.onlinePayments = true,
    this.contactless = true,
    this.atmWithdrawals = true,
    this.deliveryAddress,
  });

  bool get isFrozen => status == CardStatus.frozen;
  String get last4 => number.substring(number.length - 4);
  String get maskedNumber => '•••• •••• •••• $last4';
  String get formattedNumber =>
      [for (var i = 0; i < number.length; i += 4) number.substring(i, i + 4)].join(' ');

  PaymentCard copyWith({
    CardStatus? status,
    double? monthlyLimit,
    double? spentThisMonth,
    bool? onlinePayments,
    bool? contactless,
    bool? atmWithdrawals,
    String? holder,
  }) =>
      PaymentCard(
        id: id,
        kind: kind,
        holder: holder ?? this.holder,
        number: number,
        expiry: expiry,
        cvv: cvv,
        status: status ?? this.status,
        monthlyLimit: monthlyLimit ?? this.monthlyLimit,
        spentThisMonth: spentThisMonth ?? this.spentThisMonth,
        onlinePayments: onlinePayments ?? this.onlinePayments,
        contactless: contactless ?? this.contactless,
        atmWithdrawals: atmWithdrawals ?? this.atmWithdrawals,
        deliveryAddress: deliveryAddress,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'holder': holder,
        'number': number,
        'expiry': expiry,
        'cvv': cvv,
        'status': status.name,
        'monthlyLimit': monthlyLimit,
        'spentThisMonth': spentThisMonth,
        'onlinePayments': onlinePayments,
        'contactless': contactless,
        'atmWithdrawals': atmWithdrawals,
        'deliveryAddress': deliveryAddress,
      };

  factory PaymentCard.fromJson(Map<String, dynamic> j) => PaymentCard(
        id: j['id'],
        kind: CardKind.values.byName(j['kind']),
        holder: j['holder'],
        number: j['number'],
        expiry: j['expiry'],
        cvv: j['cvv'],
        status: CardStatus.values.byName(j['status']),
        monthlyLimit: (j['monthlyLimit'] as num).toDouble(),
        spentThisMonth: (j['spentThisMonth'] as num?)?.toDouble() ?? 0,
        onlinePayments: j['onlinePayments'] ?? true,
        contactless: j['contactless'] ?? true,
        atmWithdrawals: j['atmWithdrawals'] ?? true,
        deliveryAddress: j['deliveryAddress'],
      );
}

class UserProfile {
  final String email;
  final String passwordHash;
  final String firstName;
  final String lastName;
  final String phone;
  final String country;
  final String? dateOfBirth;
  final String? address;
  final String? city;
  final String? postalCode;
  final String accountType; // 'personal' | 'business'
  final String accountNumber;
  final String? passcode; // 4-digit app passcode
  final bool identityVerified;

  const UserProfile({
    required this.email,
    required this.passwordHash,
    this.firstName = '',
    this.lastName = '',
    this.phone = '',
    this.country = '',
    this.dateOfBirth,
    this.address,
    this.city,
    this.postalCode,
    this.accountType = 'personal',
    required this.accountNumber,
    this.passcode,
    this.identityVerified = false,
  });

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email.split('@').first : n;
  }

  UserProfile copyWith({
    String? email,
    String? passwordHash,
    String? firstName,
    String? lastName,
    String? phone,
    String? country,
    String? dateOfBirth,
    String? address,
    String? city,
    String? postalCode,
    String? accountType,
    String? passcode,
    bool? identityVerified,
  }) =>
      UserProfile(
        email: email ?? this.email,
        passwordHash: passwordHash ?? this.passwordHash,
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        phone: phone ?? this.phone,
        country: country ?? this.country,
        dateOfBirth: dateOfBirth ?? this.dateOfBirth,
        address: address ?? this.address,
        city: city ?? this.city,
        postalCode: postalCode ?? this.postalCode,
        accountType: accountType ?? this.accountType,
        accountNumber: accountNumber,
        passcode: passcode ?? this.passcode,
        identityVerified: identityVerified ?? this.identityVerified,
      );

  Map<String, dynamic> toJson() => {
        'email': email,
        'passwordHash': passwordHash,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'country': country,
        'dateOfBirth': dateOfBirth,
        'address': address,
        'city': city,
        'postalCode': postalCode,
        'accountType': accountType,
        'accountNumber': accountNumber,
        'passcode': passcode,
        'identityVerified': identityVerified,
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        email: j['email'],
        passwordHash: j['passwordHash'],
        firstName: j['firstName'] ?? '',
        lastName: j['lastName'] ?? '',
        phone: j['phone'] ?? '',
        country: j['country'] ?? '',
        dateOfBirth: j['dateOfBirth'],
        address: j['address'],
        city: j['city'],
        postalCode: j['postalCode'],
        accountType: j['accountType'] ?? 'personal',
        accountNumber: j['accountNumber'],
        passcode: j['passcode'],
        identityVerified: j['identityVerified'] ?? false,
      );

  /// Very small non-cryptographic hash for the local-only MVP. Replace with a real backend.
  static String hash(String input) => base64Encode(utf8.encode('finease::$input'));
}
