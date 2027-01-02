/// Supported currencies. Flags are bundled SVGs under assets/figma/common/.
class Currency {
  final String code;
  final String name;
  final String nameAr;
  final String symbol;
  final String flagAsset;

  const Currency(
    this.code,
    this.name,
    this.nameAr,
    this.symbol,
    this.flagAsset,
  );

  String localizedName(bool isArabic) => isArabic ? nameAr : name;

  static const usd = Currency(
    'USD',
    'US Dollar',
    'الدولار الأمريكي',
    '\$',
    'assets/figma/common/flag_us.svg',
  );
  static const eur = Currency(
    'EUR',
    'Euro',
    'اليورو',
    '€',
    'assets/figma/common/flag_eu.svg',
  );
  static const dzd = Currency(
    'DZD',
    'Algerian Dinar',
    'الدينار الجزائري',
    'د.ج ',
    'assets/figma/common/flag_dz.svg',
  );
  static const gbp = Currency(
    'GBP',
    'British Pound',
    'الجنيه الإسترليني',
    '£',
    'assets/figma/common/flag_gb.svg',
  );
  static const jpy = Currency(
    'JPY',
    'Japanese Yen',
    'الين الياباني',
    '¥',
    'assets/figma/common/flag_jp.svg',
  );
  static const chf = Currency(
    'CHF',
    'Swiss Franc',
    'الفرنك السويسري',
    'CHF ',
    'assets/figma/common/flag_ch.svg',
  );
  static const cad = Currency(
    'CAD',
    'Canadian Dollar',
    'الدولار الكندي',
    'C\$',
    'assets/figma/common/flag_ca.svg',
  );

  static const all = [usd, eur, dzd, gbp, jpy, chf, cad];

  static Currency byCode(String code) =>
      all.firstWhere((c) => c.code == code, orElse: () => usd);

  /// Mock FX rates stored as integer micro-units per 1 USD (1_000_000 = 1.000000).
  /// Used by `Money.convertCentimes` for exact integer currency conversion.
  static const usdRateMicros = <String, int>{
    'USD': 1000000,
    'EUR': 850000,
    'DZD': 134500000,
    'GBP': 740000,
    'JPY': 149500000,
    'CHF': 790000,
    'CAD': 1360000,
  };

  /// Display-only exchange rate ratio (for UI labels like `1 USD = 0.8500 EUR`).
  /// Never used for monetary calculations; use `Money.convertCentimes` instead.
  static double displayRate(String from, String to) =>
      (usdRateMicros[to] ?? 1000000) / (usdRateMicros[from] ?? 1000000);
}

enum TxType { topUp, transferOut, transferIn, exchange, cardPayment, refund }

enum TxCategory {
  transfers,
  topUps,
  exchange,
  shopping,
  food,
  transport,
  bills,
  other,
}

class AppTransaction {
  final String id;
  final TxType type;
  final TxCategory category;
  final String title;
  final String subtitle;

  /// Signed integer amount in minor units (centimes): negative = debit, positive = credit.
  final int amountCentimes;
  final String currency;
  final DateTime date;
  final String? note;
  final String status; // 'completed' | 'pending' | 'failed' | 'refunded'
  final String? idempotencyKey;

  const AppTransaction({
    required this.id,
    required this.type,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.amountCentimes,
    required this.currency,
    required this.date,
    this.note,
    this.status = 'completed',
    this.idempotencyKey,
  });

  bool get isIncome => amountCentimes > 0;

  AppTransaction copyWith({String? status, String? subtitle}) => AppTransaction(
        id: id,
        type: type,
        category: category,
        title: title,
        subtitle: subtitle ?? this.subtitle,
        amountCentimes: amountCentimes,
        currency: currency,
        date: date,
        note: note,
        status: status ?? this.status,
        idempotencyKey: idempotencyKey,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'category': category.name,
        'title': title,
        'subtitle': subtitle,
        'amountCentimes': amountCentimes,
        'currency': currency,
        'date': date.toIso8601String(),
        'note': note,
        'status': status,
        'idempotencyKey': idempotencyKey,
      };

  factory AppTransaction.fromJson(Map<String, dynamic> j) => AppTransaction(
        id: j['id'] as String,
        type: TxType.values.byName(j['type'] as String),
        category: TxCategory.values.byName((j['category'] as String?) ?? 'other'),
        title: j['title'] as String,
        subtitle: (j['subtitle'] as String?) ?? '',
        amountCentimes: (j['amountCentimes'] as int),
        currency: j['currency'] as String,
        date: DateTime.parse(j['date'] as String),
        note: j['note'] as String?,
        status: (j['status'] as String?) ?? 'completed',
        idempotencyKey: j['idempotencyKey'] as String?,
      );
}

class Contact {
  final String id;
  final String name;
  final String accountNumber;
  final String? bank;

  const Contact({
    required this.id,
    required this.name,
    required this.accountNumber,
    this.bank,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'accountNumber': accountNumber,
        'bank': bank,
      };

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
        id: j['id'] as String,
        name: j['name'] as String,
        accountNumber: j['accountNumber'] as String,
        bank: j['bank'] as String?,
      );
}

enum CardKind { virtual, physical, linked }

/// Text-only card network/type classification (never renders third-party logos).
enum CardNetwork { finease, edahabia, cib, visa }

enum CardStatus { active, ordered, frozen, lost }

/// Delivery tracking lifecycle for ordered physical Finease cards.
enum CardOrderStatus { none, ordered, producing, shipped, delivered }

/// Tokenized payment card (Finease virtual/physical or linked Edahabia/CIB/Visa).
///
/// SECURITY: Never stores full card numbers (PAN) or CVV. Only an opaque
/// [token], sanitized 4-digit [last4], and [expiry] are kept.
class PaymentCard {
  final String id;
  final CardKind kind;
  final CardNetwork network;
  final String holder;
  final String token; // opaque mock token, never a PAN
  final String last4; // guaranteed <= 4 safe trailing digits
  final String expiry; // MM/YY
  final CardStatus status;
  final int monthlyLimitCentimes;
  final int spentThisMonthCentimes;
  final bool onlinePayments;
  final bool contactless;
  final bool atmWithdrawals;
  final String? deliveryAddress;
  final String? bankName;
  final String? nickname;
  final bool isDefault;
  final CardOrderStatus orderStatus;
  final DateTime? orderedAt;

  const PaymentCard({
    required this.id,
    required this.kind,
    this.network = CardNetwork.finease,
    required this.holder,
    required this.token,
    required this.last4,
    required this.expiry,
    this.status = CardStatus.active,
    this.monthlyLimitCentimes = 500000, // 5,000.00
    this.spentThisMonthCentimes = 0,
    this.onlinePayments = true,
    this.contactless = true,
    this.atmWithdrawals = true,
    this.deliveryAddress,
    this.bankName,
    this.nickname,
    this.isDefault = false,
    this.orderStatus = CardOrderStatus.none,
    this.orderedAt,
  });

  /// Safely extracts up to 4 trailing digits without throwing RangeError.
  static String sanitizeLast4(String? raw) {
    final digits = (raw ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '0000';
    if (digits.length <= 4) return digits.padLeft(4, '0');
    return digits.substring(digits.length - 4);
  }

  bool get isFrozen => status == CardStatus.frozen;
  bool get isLost => status == CardStatus.lost;
  bool get isLinked => kind == CardKind.linked;
  bool get isUsable => status == CardStatus.active || status == CardStatus.ordered;
  String get safeLast4 => sanitizeLast4(last4);
  String get maskedNumber => '•••• •••• •••• $safeLast4';

  /// Text-only network badge (no third-party logos).
  String get networkLabel => switch (network) {
        CardNetwork.finease => 'Finease',
        CardNetwork.edahabia => 'EDAHABIA',
        CardNetwork.cib => 'CIB',
        CardNetwork.visa => 'VISA',
      };

  String get displayName {
    if (nickname != null && nickname!.trim().isNotEmpty) {
      return nickname!.trim();
    }
    if (isLinked) {
      final issuer = (bankName != null && bankName!.trim().isNotEmpty)
          ? ' • ${bankName!.trim()}'
          : '';
      return '$networkLabel$issuer';
    }
    return kind == CardKind.physical ? 'Finease Physical' : 'Finease Virtual';
  }

  PaymentCard copyWith({
    CardStatus? status,
    int? monthlyLimitCentimes,
    int? spentThisMonthCentimes,
    bool? onlinePayments,
    bool? contactless,
    bool? atmWithdrawals,
    String? holder,
    String? bankName,
    String? nickname,
    bool clearNickname = false,
    bool? isDefault,
    CardOrderStatus? orderStatus,
    DateTime? orderedAt,
  }) =>
      PaymentCard(
        id: id,
        kind: kind,
        network: network,
        holder: holder ?? this.holder,
        token: token,
        last4: safeLast4,
        expiry: expiry,
        status: status ?? this.status,
        monthlyLimitCentimes: monthlyLimitCentimes ?? this.monthlyLimitCentimes,
        spentThisMonthCentimes:
            spentThisMonthCentimes ?? this.spentThisMonthCentimes,
        onlinePayments: onlinePayments ?? this.onlinePayments,
        contactless: contactless ?? this.contactless,
        atmWithdrawals: atmWithdrawals ?? this.atmWithdrawals,
        deliveryAddress: deliveryAddress,
        bankName: bankName ?? this.bankName,
        nickname: clearNickname ? null : (nickname ?? this.nickname),
        isDefault: isDefault ?? this.isDefault,
        orderStatus: orderStatus ?? this.orderStatus,
        orderedAt: orderedAt ?? this.orderedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'network': network.name,
        'holder': holder,
        'token': token,
        'last4': safeLast4,
        'expiry': expiry,
        'status': status.name,
        'monthlyLimitCentimes': monthlyLimitCentimes,
        'spentThisMonthCentimes': spentThisMonthCentimes,
        'onlinePayments': onlinePayments,
        'contactless': contactless,
        'atmWithdrawals': atmWithdrawals,
        'deliveryAddress': deliveryAddress,
        'bankName': bankName,
        'nickname': nickname,
        'isDefault': isDefault,
        'orderStatus': orderStatus.name,
        'orderedAt': orderedAt?.toIso8601String(),
      };

  factory PaymentCard.fromJson(Map<String, dynamic> j) => PaymentCard(
        id: j['id'] as String,
        kind: CardKind.values.firstWhere(
          (e) => e.name == j['kind'],
          orElse: () => CardKind.virtual,
        ),
        network: CardNetwork.values.firstWhere(
          (e) => e.name == j['network'],
          orElse: () => CardNetwork.finease,
        ),
        holder: j['holder'] as String,
        token: (j['token'] as String?) ?? 'tok_fin_${j['id']}',
        last4: sanitizeLast4(j['last4'] as String?),
        expiry: j['expiry'] as String,
        status: CardStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => CardStatus.active,
        ),
        monthlyLimitCentimes: (j['monthlyLimitCentimes'] as int),
        spentThisMonthCentimes: (j['spentThisMonthCentimes'] as int?) ?? 0,
        onlinePayments: (j['onlinePayments'] as bool?) ?? true,
        contactless: (j['contactless'] as bool?) ?? true,
        atmWithdrawals: (j['atmWithdrawals'] as bool?) ?? true,
        deliveryAddress: j['deliveryAddress'] as String?,
        bankName: j['bankName'] as String?,
        nickname: j['nickname'] as String?,
        isDefault: (j['isDefault'] as bool?) ?? false,
        orderStatus: CardOrderStatus.values.firstWhere(
          (e) => e.name == j['orderStatus'],
          orElse: () => CardOrderStatus.none,
        ),
        orderedAt: j['orderedAt'] != null
            ? DateTime.tryParse(j['orderedAt'] as String)
            : null,
      );
}

class ScheduledDeposit {
  final String id;
  final int amountCentimes;
  final String currency;
  final String frequency; // 'Weekly' | 'Bi-weekly' | 'Monthly'
  final int dayOfMonth;
  final String goalName;
  final bool active;

  const ScheduledDeposit({
    required this.id,
    required this.amountCentimes,
    required this.currency,
    required this.frequency,
    required this.dayOfMonth,
    required this.goalName,
    this.active = true,
  });

  ScheduledDeposit copyWith({
    bool? active,
    int? amountCentimes,
    String? frequency,
  }) =>
      ScheduledDeposit(
        id: id,
        amountCentimes: amountCentimes ?? this.amountCentimes,
        currency: currency,
        frequency: frequency ?? this.frequency,
        dayOfMonth: dayOfMonth,
        goalName: goalName,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'amountCentimes': amountCentimes,
        'currency': currency,
        'frequency': frequency,
        'dayOfMonth': dayOfMonth,
        'goalName': goalName,
        'active': active,
      };

  factory ScheduledDeposit.fromJson(Map<String, dynamic> j) => ScheduledDeposit(
        id: j['id'] as String,
        amountCentimes: (j['amountCentimes'] as int),
        currency: j['currency'] as String,
        frequency: j['frequency'] as String,
        dayOfMonth: (j['dayOfMonth'] as int?) ?? 1,
        goalName: (j['goalName'] as String?) ?? 'Savings',
        active: (j['active'] as bool?) ?? true,
      );
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime date;
  final bool read;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    this.read = false,
  });

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        title: title,
        body: body,
        date: date,
        read: read ?? this.read,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'date': date.toIso8601String(),
        'read': read,
      };

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        date: DateTime.parse(j['date'] as String),
        read: (j['read'] as bool?) ?? false,
      );
}

/// User profile metadata (no password hashes or plaintext PINs stored here;
/// credentials live in `SecretStorage` keyed by [id]).
class UserProfile {
  final String id;
  final String email;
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
  final bool identityVerified;

  /// KYC verification lifecycle status.
  final KycStatus kycStatus;

  /// True after migrating from v1 (plaintext passcode deleted) until the user sets a new PIN.
  final bool requiresPinReset;

  /// Consecutive failed 6-digit transaction PIN attempts (persisted per user).
  final int failedPinAttempts;

  /// Timestamp until which transaction PIN verification is locked after 3 failures.
  final DateTime? pinLockedUntil;

  const UserProfile({
    required this.id,
    required this.email,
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
    this.identityVerified = false,
    KycStatus? kycStatus,
    this.requiresPinReset = false,
    this.failedPinAttempts = 0,
    this.pinLockedUntil,
  }) : kycStatus = kycStatus ??
            (identityVerified ? KycStatus.verified : KycStatus.notSubmitted);

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email.split('@').first : n;
  }

  UserProfile copyWith({
    String? email,
    String? firstName,
    String? lastName,
    String? phone,
    String? country,
    String? dateOfBirth,
    String? address,
    String? city,
    String? postalCode,
    String? accountType,
    bool? identityVerified,
    KycStatus? kycStatus,
    bool? requiresPinReset,
    int? failedPinAttempts,
    DateTime? pinLockedUntil,
    bool clearPinLock = false,
  }) {
    final nextKyc = kycStatus ?? this.kycStatus;
    final nextVerified = kycStatus != null
        ? kycStatus == KycStatus.verified
        : (identityVerified ?? this.identityVerified);
    return UserProfile(
      id: id,
      email: email ?? this.email,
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
      identityVerified: nextVerified,
      kycStatus: nextKyc,
      requiresPinReset: requiresPinReset ?? this.requiresPinReset,
      failedPinAttempts: failedPinAttempts ?? this.failedPinAttempts,
      pinLockedUntil:
          clearPinLock ? null : (pinLockedUntil ?? this.pinLockedUntil),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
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
        'identityVerified': identityVerified,
        'kycStatus': kycStatus.name,
        'requiresPinReset': requiresPinReset,
        'failedPinAttempts': failedPinAttempts,
        'pinLockedUntil': pinLockedUntil?.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) {
    final verified = (j['identityVerified'] as bool?) ?? false;
    final rawKyc = j['kycStatus'] as String?;
    final parsedKyc = rawKyc != null
        ? KycStatus.values.firstWhere(
            (e) => e.name == rawKyc,
            orElse: () =>
                verified ? KycStatus.verified : KycStatus.notSubmitted,
          )
        : (verified ? KycStatus.verified : KycStatus.notSubmitted);
    return UserProfile(
      id: j['id'] as String,
      email: j['email'] as String,
      firstName: (j['firstName'] as String?) ?? '',
      lastName: (j['lastName'] as String?) ?? '',
      phone: (j['phone'] as String?) ?? '',
      country: (j['country'] as String?) ?? '',
      dateOfBirth: j['dateOfBirth'] as String?,
      address: j['address'] as String?,
      city: j['city'] as String?,
      postalCode: j['postalCode'] as String?,
      accountType: (j['accountType'] as String?) ?? 'personal',
      accountNumber: j['accountNumber'] as String,
      identityVerified: parsedKyc == KycStatus.verified,
      kycStatus: parsedKyc,
      requiresPinReset: (j['requiresPinReset'] as bool?) ?? false,
      failedPinAttempts: (j['failedPinAttempts'] as num?)?.toInt() ?? 0,
      pinLockedUntil: j['pinLockedUntil'] != null
          ? DateTime.tryParse(j['pinLockedUntil'] as String)
          : null,
    );
  }
}

/// KYC verification lifecycle states.
enum KycStatus { notSubmitted, pending, verified, rejected }

/// Supported Algerian / international identity document types for KYC.
enum KycDocumentType { nationalId, passport, driverLicense }

/// Per-user KYC submission record (ID document photos + selfie + review state).
class KycSubmission {
  final String id;
  final String userId;
  final KycDocumentType documentType;
  final String? documentRef; // Masked last 4 characters only
  final String idFrontPath;
  final String? idBackPath;
  final String selfiePath;
  final KycStatus status;
  final DateTime submittedAt;
  final DateTime? reviewedAt;
  final String? rejectionReason;

  const KycSubmission({
    required this.id,
    required this.userId,
    required this.documentType,
    this.documentRef,
    required this.idFrontPath,
    this.idBackPath,
    required this.selfiePath,
    required this.status,
    required this.submittedAt,
    this.reviewedAt,
    this.rejectionReason,
  });

  KycSubmission copyWith({
    KycStatus? status,
    DateTime? reviewedAt,
    String? rejectionReason,
    bool clearRejectionReason = false,
  }) =>
      KycSubmission(
        id: id,
        userId: userId,
        documentType: documentType,
        documentRef: documentRef,
        idFrontPath: idFrontPath,
        idBackPath: idBackPath,
        selfiePath: selfiePath,
        status: status ?? this.status,
        submittedAt: submittedAt,
        reviewedAt: reviewedAt ?? this.reviewedAt,
        rejectionReason: clearRejectionReason
            ? null
            : (rejectionReason ?? this.rejectionReason),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'documentType': documentType.name,
        'documentRef': documentRef,
        'idFrontPath': idFrontPath,
        'idBackPath': idBackPath,
        'selfiePath': selfiePath,
        'status': status.name,
        'submittedAt': submittedAt.toIso8601String(),
        'reviewedAt': reviewedAt?.toIso8601String(),
        'rejectionReason': rejectionReason,
      };

  factory KycSubmission.fromJson(Map<String, dynamic> j) => KycSubmission(
        id: j['id'] as String,
        userId: j['userId'] as String,
        documentType: KycDocumentType.values.firstWhere(
          (e) => e.name == j['documentType'],
          orElse: () => KycDocumentType.nationalId,
        ),
        documentRef: j['documentRef'] as String?,
        idFrontPath: j['idFrontPath'] as String,
        idBackPath: j['idBackPath'] as String?,
        selfiePath: j['selfiePath'] as String,
        status: KycStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => KycStatus.pending,
        ),
        submittedAt: DateTime.parse(j['submittedAt'] as String),
        reviewedAt: j['reviewedAt'] != null
            ? DateTime.tryParse(j['reviewedAt'] as String)
            : null,
        rejectionReason: j['rejectionReason'] as String?,
      );
}

/// Structured outcome of a 6-digit transaction PIN verification attempt.
class PinVerifyResult {
  final bool success;
  final bool locked;
  final int attemptsRemaining;
  final Duration? lockRemaining;
  final String? errorCode;

  const PinVerifyResult({
    required this.success,
    this.locked = false,
    this.attemptsRemaining = 0,
    this.lockRemaining,
    this.errorCode,
  });
}

/// Deposit channels supported for Algeria.
enum DepositMethod { algerianBank, baridiMob, linkedCard }

/// Review status for manual bank / BaridiMob transfer deposits.
enum DepositStatus { pending, approved, rejected }

/// Per-user deposit request (bank RIB or BaridiMob RIP transfer awaiting review).
class DepositRequest {
  final String id;
  final String userId;
  final DepositMethod method;
  final String providerName;
  final String destinationAccount20; // Demo RIB or RIP
  final String reference;
  final int amountCentimes;
  final String currency;
  final String receiptPath;
  final DepositStatus status;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? rejectionReason;

  const DepositRequest({
    required this.id,
    required this.userId,
    required this.method,
    required this.providerName,
    required this.destinationAccount20,
    required this.reference,
    required this.amountCentimes,
    required this.currency,
    required this.receiptPath,
    required this.status,
    required this.createdAt,
    this.reviewedAt,
    this.rejectionReason,
  });

  DepositRequest copyWith({
    DepositStatus? status,
    DateTime? reviewedAt,
    String? rejectionReason,
  }) =>
      DepositRequest(
        id: id,
        userId: userId,
        method: method,
        providerName: providerName,
        destinationAccount20: destinationAccount20,
        reference: reference,
        amountCentimes: amountCentimes,
        currency: currency,
        receiptPath: receiptPath,
        status: status ?? this.status,
        createdAt: createdAt,
        reviewedAt: reviewedAt ?? this.reviewedAt,
        rejectionReason: rejectionReason ?? this.rejectionReason,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'method': method.name,
        'providerName': providerName,
        'destinationAccount20': destinationAccount20,
        'reference': reference,
        'amountCentimes': amountCentimes,
        'currency': currency,
        'receiptPath': receiptPath,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'reviewedAt': reviewedAt?.toIso8601String(),
        'rejectionReason': rejectionReason,
      };

  factory DepositRequest.fromJson(Map<String, dynamic> j) => DepositRequest(
        id: j['id'] as String,
        userId: j['userId'] as String,
        method: DepositMethod.values.firstWhere(
          (e) => e.name == j['method'],
          orElse: () => DepositMethod.algerianBank,
        ),
        providerName: j['providerName'] as String,
        destinationAccount20: j['destinationAccount20'] as String,
        reference: j['reference'] as String,
        amountCentimes: (j['amountCentimes'] as num).toInt(),
        currency: (j['currency'] as String?) ?? 'DZD',
        receiptPath: j['receiptPath'] as String,
        status: DepositStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => DepositStatus.pending,
        ),
        createdAt: DateTime.parse(j['createdAt'] as String),
        reviewedAt: j['reviewedAt'] != null
            ? DateTime.tryParse(j['reviewedAt'] as String)
            : null,
        rejectionReason: j['rejectionReason'] as String?,
      );
}

/// Online subscription lifecycle states.
enum SubscriptionStatus { active, paused, cancelled, paymentFailed }

enum SubscriptionCycle { monthly, yearly }

/// Payment record for a single subscription billing event.
class SubscriptionPaymentRecord {
  final String id;
  final DateTime date;
  final int amountCentimes;
  final String currency;
  final String status; // 'paid' | 'failed' | 'retried_paid' | 'refunded'
  final String sourceLabel;
  final String idempotencyKey;

  const SubscriptionPaymentRecord({
    required this.id,
    required this.date,
    required this.amountCentimes,
    required this.currency,
    required this.status,
    required this.sourceLabel,
    required this.idempotencyKey,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'amountCentimes': amountCentimes,
        'currency': currency,
        'status': status,
        'sourceLabel': sourceLabel,
        'idempotencyKey': idempotencyKey,
      };

  factory SubscriptionPaymentRecord.fromJson(Map<String, dynamic> j) =>
      SubscriptionPaymentRecord(
        id: j['id'] as String,
        date: DateTime.parse(j['date'] as String),
        amountCentimes: (j['amountCentimes'] as num).toInt(),
        currency: (j['currency'] as String?) ?? 'DZD',
        status: (j['status'] as String?) ?? 'paid',
        sourceLabel: (j['sourceLabel'] as String?) ?? 'Finease Wallet',
        idempotencyKey: (j['idempotencyKey'] as String?) ?? '',
      );
}

/// Per-user online subscription stored inside [UserVault].
class UserSubscription {
  final String id;
  final String userId;
  final String serviceId;
  final String serviceName;
  final String category;
  final String planName;
  final int amountCentimes;
  final String currency;
  final SubscriptionCycle cycle;
  final String? paymentCardId; // null => Finease DZD Wallet
  final String paymentSourceLabel;
  final SubscriptionStatus status;
  final bool autoRenew;
  final DateTime nextBillingDate;
  final String? lastRemindedCycleKey;
  final List<SubscriptionPaymentRecord> history;

  const UserSubscription({
    required this.id,
    required this.userId,
    required this.serviceId,
    required this.serviceName,
    required this.category,
    required this.planName,
    required this.amountCentimes,
    this.currency = 'DZD',
    required this.cycle,
    this.paymentCardId,
    required this.paymentSourceLabel,
    this.status = SubscriptionStatus.active,
    this.autoRenew = true,
    required this.nextBillingDate,
    this.lastRemindedCycleKey,
    this.history = const [],
  });

  String get currentCycleKey =>
      '${nextBillingDate.year}-${nextBillingDate.month.toString().padLeft(2, '0')}-${nextBillingDate.day.toString().padLeft(2, '0')}';

  bool isDueWithinDays(DateTime now, int days) {
    if (status != SubscriptionStatus.active || !autoRenew) return false;
    final diff = nextBillingDate.difference(now);
    return !diff.isNegative && diff.inHours <= days * 24;
  }

  UserSubscription copyWith({
    String? paymentCardId,
    bool clearPaymentCardId = false,
    String? paymentSourceLabel,
    SubscriptionStatus? status,
    bool? autoRenew,
    DateTime? nextBillingDate,
    String? lastRemindedCycleKey,
    List<SubscriptionPaymentRecord>? history,
  }) =>
      UserSubscription(
        id: id,
        userId: userId,
        serviceId: serviceId,
        serviceName: serviceName,
        category: category,
        planName: planName,
        amountCentimes: amountCentimes,
        currency: currency,
        cycle: cycle,
        paymentCardId:
            clearPaymentCardId ? null : (paymentCardId ?? this.paymentCardId),
        paymentSourceLabel: paymentSourceLabel ?? this.paymentSourceLabel,
        status: status ?? this.status,
        autoRenew: autoRenew ?? this.autoRenew,
        nextBillingDate: nextBillingDate ?? this.nextBillingDate,
        lastRemindedCycleKey:
            lastRemindedCycleKey ?? this.lastRemindedCycleKey,
        history: history ?? this.history,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'serviceId': serviceId,
        'serviceName': serviceName,
        'category': category,
        'planName': planName,
        'amountCentimes': amountCentimes,
        'currency': currency,
        'cycle': cycle.name,
        'paymentCardId': paymentCardId,
        'paymentSourceLabel': paymentSourceLabel,
        'status': status.name,
        'autoRenew': autoRenew,
        'nextBillingDate': nextBillingDate.toIso8601String(),
        'lastRemindedCycleKey': lastRemindedCycleKey,
        'history': history.map((h) => h.toJson()).toList(),
      };

  factory UserSubscription.fromJson(Map<String, dynamic> j) => UserSubscription(
        id: j['id'] as String,
        userId: j['userId'] as String,
        serviceId: j['serviceId'] as String,
        serviceName: j['serviceName'] as String,
        category: (j['category'] as String?) ?? 'custom',
        planName: j['planName'] as String,
        amountCentimes: (j['amountCentimes'] as num).toInt(),
        currency: (j['currency'] as String?) ?? 'DZD',
        cycle: SubscriptionCycle.values.firstWhere(
          (e) => e.name == j['cycle'],
          orElse: () => SubscriptionCycle.monthly,
        ),
        paymentCardId: j['paymentCardId'] as String?,
        paymentSourceLabel:
            (j['paymentSourceLabel'] as String?) ?? 'Finease Wallet',
        status: SubscriptionStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => SubscriptionStatus.active,
        ),
        autoRenew: (j['autoRenew'] as bool?) ?? true,
        nextBillingDate: DateTime.parse(j['nextBillingDate'] as String),
        lastRemindedCycleKey: j['lastRemindedCycleKey'] as String?,
        history: (j['history'] as List? ?? [])
            .map((e) =>
                SubscriptionPaymentRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Per-user isolated financial vault.
///
/// Every registered user has their own [UserVault] keyed by `userId`, ensuring
/// one user can never read or mutate another user's balances, cards, contacts,
/// transactions, KYC submission, deposits, subscriptions, or notifications.
class UserVault {
  String selectedCurrency;
  Map<String, int> balancesCentimes;
  List<AppTransaction> transactions;
  List<PaymentCard> cards;
  List<Contact> contacts;
  List<ScheduledDeposit> scheduledDeposits;
  List<AppNotification> notifications;
  KycSubmission? kycSubmission;
  List<DepositRequest> depositRequests;
  List<UserSubscription> subscriptions;

  /// Maps processed `idempotencyKey` -> resulting transaction ID.
  Map<String, String> idempotencyRegistry;

  UserVault({
    this.selectedCurrency = 'USD',
    Map<String, int>? balancesCentimes,
    List<AppTransaction>? transactions,
    List<PaymentCard>? cards,
    List<Contact>? contacts,
    List<ScheduledDeposit>? scheduledDeposits,
    List<AppNotification>? notifications,
    this.kycSubmission,
    List<DepositRequest>? depositRequests,
    List<UserSubscription>? subscriptions,
    Map<String, String>? idempotencyRegistry,
  })  : balancesCentimes = balancesCentimes ??
            {for (final c in Currency.all) c.code: 0},
        transactions = transactions ?? [],
        cards = cards ?? [],
        contacts = contacts ?? [],
        scheduledDeposits = scheduledDeposits ?? [],
        notifications = notifications ?? [],
        depositRequests = depositRequests ?? [],
        subscriptions = subscriptions ?? [],
        idempotencyRegistry = idempotencyRegistry ?? {};

  UserVault deepCopy() => UserVault(
        selectedCurrency: selectedCurrency,
        balancesCentimes: Map<String, int>.from(balancesCentimes),
        transactions: List<AppTransaction>.from(transactions),
        cards: List<PaymentCard>.from(cards),
        contacts: List<Contact>.from(contacts),
        scheduledDeposits: List<ScheduledDeposit>.from(scheduledDeposits),
        notifications: List<AppNotification>.from(notifications),
        kycSubmission: kycSubmission,
        depositRequests: List<DepositRequest>.from(depositRequests),
        subscriptions: List<UserSubscription>.from(subscriptions),
        idempotencyRegistry: Map<String, String>.from(idempotencyRegistry),
      );

  Map<String, dynamic> toJson() => {
        'selectedCurrency': selectedCurrency,
        'balancesCentimes': balancesCentimes,
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'cards': cards.map((c) => c.toJson()).toList(),
        'contacts': contacts.map((c) => c.toJson()).toList(),
        'scheduledDeposits': scheduledDeposits.map((d) => d.toJson()).toList(),
        'notifications': notifications.map((n) => n.toJson()).toList(),
        'kycSubmission': kycSubmission?.toJson(),
        'depositRequests': depositRequests.map((d) => d.toJson()).toList(),
        'subscriptions': subscriptions.map((s) => s.toJson()).toList(),
        'idempotencyRegistry': idempotencyRegistry,
      };

  factory UserVault.fromJson(Map<String, dynamic> j) => UserVault(
        selectedCurrency: (j['selectedCurrency'] as String?) ?? 'USD',
        balancesCentimes: (j['balancesCentimes'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        transactions: (j['transactions'] as List? ?? [])
            .map((e) => AppTransaction.fromJson(e as Map<String, dynamic>))
            .toList(),
        cards: (j['cards'] as List? ?? [])
            .map((e) => PaymentCard.fromJson(e as Map<String, dynamic>))
            .toList(),
        contacts: (j['contacts'] as List? ?? [])
            .map((e) => Contact.fromJson(e as Map<String, dynamic>))
            .toList(),
        scheduledDeposits: (j['scheduledDeposits'] as List? ?? [])
            .map((e) => ScheduledDeposit.fromJson(e as Map<String, dynamic>))
            .toList(),
        notifications: (j['notifications'] as List? ?? [])
            .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
            .toList(),
        kycSubmission: j['kycSubmission'] != null
            ? KycSubmission.fromJson(j['kycSubmission'] as Map<String, dynamic>)
            : null,
        depositRequests: (j['depositRequests'] as List? ?? [])
            .map((e) => DepositRequest.fromJson(e as Map<String, dynamic>))
            .toList(),
        subscriptions: (j['subscriptions'] as List? ?? [])
            .map((e) => UserSubscription.fromJson(e as Map<String, dynamic>))
            .toList(),
        idempotencyRegistry:
            (j['idempotencyRegistry'] as Map<String, dynamic>? ?? {})
                .map((k, v) => MapEntry(k, v as String)),
      );
}
