import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

class ScheduledDeposit {
  final String id;
  final double amount;
  final String currency;
  final String frequency; // 'Weekly' | 'Bi-weekly' | 'Monthly'
  final int dayOfMonth;
  final String goalName;
  final bool active;

  const ScheduledDeposit({
    required this.id,
    required this.amount,
    required this.currency,
    required this.frequency,
    required this.dayOfMonth,
    required this.goalName,
    this.active = true,
  });

  ScheduledDeposit copyWith({bool? active, double? amount, String? frequency}) =>
      ScheduledDeposit(
        id: id,
        amount: amount ?? this.amount,
        currency: currency,
        frequency: frequency ?? this.frequency,
        dayOfMonth: dayOfMonth,
        goalName: goalName,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'currency': currency,
        'frequency': frequency,
        'dayOfMonth': dayOfMonth,
        'goalName': goalName,
        'active': active,
      };

  factory ScheduledDeposit.fromJson(Map<String, dynamic> j) => ScheduledDeposit(
        id: j['id'],
        amount: (j['amount'] as num).toDouble(),
        currency: j['currency'],
        frequency: j['frequency'],
        dayOfMonth: j['dayOfMonth'] ?? 1,
        goalName: j['goalName'] ?? 'Savings',
        active: j['active'] ?? true,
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
        id: j['id'],
        title: j['title'],
        body: j['body'],
        date: DateTime.parse(j['date']),
        read: j['read'] ?? false,
      );
}

/// Central local-first store for the FinEase MVP, backed by SharedPreferences.
class AppStore extends ChangeNotifier {
  static const _kStorageKey = 'finease_mvp_state_v1';
  static const _uuid = Uuid();

  bool _initialized = false;
  bool get initialized => _initialized;

  bool hasSeenOnboarding = false;
  bool isAuthenticated = false;
  int currentTab = 0; // 0: Home, 1: Cards, 2: Transfers, 3: Insights, 4: Profile
  String localeCode = 'en'; // 'en' | 'ar'

  UserProfile? user;
  final List<UserProfile> registeredUsers = [];

  String selectedCurrency = 'USD';
  Map<String, double> balances = {
    'USD': 2450.00,
    'EUR': 640.50,
    'DZD': 45000.00,
    'GBP': 310.00,
    'JPY': 0,
    'CHF': 0,
    'CAD': 0,
  };

  List<AppTransaction> transactions = [];
  List<PaymentCard> cards = [];
  List<Contact> contacts = [];
  List<ScheduledDeposit> scheduledDeposits = [];
  List<AppNotification> notifications = [];

  bool notificationsEnabled = true;
  bool biometricsEnabled = false;

  // Draft registration state while walking through sign-up wizard
  String draftEmail = '';
  String draftAccountType = 'personal';
  String draftCountry = 'United States';
  String draftPhone = '';
  String draftPassword = '';
  String draftFirstName = '';
  String draftLastName = '';
  String draftDob = '';
  String draftAddress = '';
  String draftPasscode = '1234';

  double get currentBalance => balances[selectedCurrency] ?? 0.0;
  Currency get currencyObj => Currency.byCode(selectedCurrency);

  int get unreadNotificationCount => notifications.where((n) => !n.read).length;

  List<AppTransaction> get currentCurrencyTransactions =>
      transactions.where((t) => t.currency == selectedCurrency).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  List<AppTransaction> get allTransactionsSorted =>
      [...transactions]..sort((a, b) => b.date.compareTo(a.date));

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kStorageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _loadFromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _seedDemoData();
      }
    } else {
      _seedDemoData();
    }
    _initialized = true;
    notifyListeners();
  }

  void _seedDemoData() {
    final demoUser = UserProfile(
      email: 'john.doe@finease.com',
      passwordHash: UserProfile.hash('Password123!'),
      firstName: 'John',
      lastName: 'Doe',
      phone: '+1 (555) 234-5678',
      country: 'United States',
      dateOfBirth: '1994-05-14',
      address: '420 Market Street, Apt 12B',
      city: 'San Francisco',
      postalCode: '94105',
      accountType: 'personal',
      accountNumber: '167894264852',
      passcode: '1234',
      identityVerified: true,
    );
    registeredUsers
      ..clear()
      ..add(demoUser);
    user = demoUser;
    selectedCurrency = 'USD';
    balances = {
      'USD': 2450.00,
      'EUR': 640.50,
      'DZD': 45000.00,
      'GBP': 310.00,
      'JPY': 18500.00,
      'CHF': 0.0,
      'CAD': 0.0,
    };

    final now = DateTime.now();
    contacts = [
      const Contact(
        id: 'c1',
        name: 'Kristin Watson',
        accountNumber: '851593578426',
        bank: 'FinEase Bank',
      ),
      const Contact(
        id: 'c2',
        name: 'Darrell Steward',
        accountNumber: '492018374651',
        bank: 'Chase Bank',
      ),
      const Contact(
        id: 'c3',
        name: 'Savannah Nguyen',
        accountNumber: '738291046528',
        bank: 'FinEase Bank',
      ),
      const Contact(
        id: 'c4',
        name: 'Devon Lane',
        accountNumber: '619482735109',
        bank: 'Revolut EU',
      ),
      const Contact(
        id: 'c5',
        name: 'Eleanor Pena',
        accountNumber: '309481726450',
        bank: 'Monzo UK',
      ),
    ];

    cards = [
      const PaymentCard(
        id: 'card_virtual_1',
        kind: CardKind.virtual,
        holder: 'John Doe',
        number: '1234954624863971',
        expiry: '05/27',
        cvv: '482',
        status: CardStatus.active,
        monthlyLimit: 5000,
        spentThisMonth: 1248.50,
        onlinePayments: true,
        contactless: true,
        atmWithdrawals: false,
      ),
    ];

    transactions = [
      AppTransaction(
        id: 'tx_1',
        type: TxType.topUp,
        category: TxCategory.topUps,
        title: 'Card Top Up',
        subtitle: 'Visa •••• 4242',
        amount: 1500.00,
        currency: 'USD',
        date: now.subtract(const Duration(hours: 3)),
      ),
      AppTransaction(
        id: 'tx_2',
        type: TxType.transferOut,
        category: TxCategory.transfers,
        title: 'Kristin Watson',
        subtitle: 'Standard transfer',
        amount: -120.00,
        currency: 'USD',
        date: now.subtract(const Duration(days: 1, hours: 2)),
        note: 'Dinner split',
      ),
      AppTransaction(
        id: 'tx_3',
        type: TxType.cardPayment,
        category: TxCategory.food,
        title: 'Blue Bottle Coffee',
        subtitle: 'Virtual Card ••3971',
        amount: -14.75,
        currency: 'USD',
        date: now.subtract(const Duration(days: 2)),
      ),
      AppTransaction(
        id: 'tx_4',
        type: TxType.cardPayment,
        category: TxCategory.shopping,
        title: 'Apple Store',
        subtitle: 'Virtual Card ••3971',
        amount: -249.00,
        currency: 'USD',
        date: now.subtract(const Duration(days: 4)),
      ),
      AppTransaction(
        id: 'tx_5',
        type: TxType.cardPayment,
        category: TxCategory.transport,
        title: 'Uber Trip',
        subtitle: 'Virtual Card ••3971',
        amount: -32.40,
        currency: 'USD',
        date: now.subtract(const Duration(days: 5)),
      ),
      AppTransaction(
        id: 'tx_6',
        type: TxType.cardPayment,
        category: TxCategory.bills,
        title: 'Spotify Family',
        subtitle: 'Recurring subscription',
        amount: -16.99,
        currency: 'USD',
        date: now.subtract(const Duration(days: 7)),
      ),
      AppTransaction(
        id: 'tx_7',
        type: TxType.transferIn,
        category: TxCategory.transfers,
        title: 'Darrell Steward',
        subtitle: 'Incoming transfer',
        amount: 420.00,
        currency: 'USD',
        date: now.subtract(const Duration(days: 9)),
        note: 'Freelance UI audit',
      ),
      AppTransaction(
        id: 'tx_8',
        type: TxType.exchange,
        category: TxCategory.exchange,
        title: 'USD → EUR',
        subtitle: 'Currency exchange',
        amount: -200.00,
        currency: 'USD',
        date: now.subtract(const Duration(days: 11)),
      ),
      AppTransaction(
        id: 'tx_9',
        type: TxType.exchange,
        category: TxCategory.exchange,
        title: 'USD → EUR',
        subtitle: 'Currency exchange',
        amount: 170.00,
        currency: 'EUR',
        date: now.subtract(const Duration(days: 11)),
      ),
      AppTransaction(
        id: 'tx_10',
        type: TxType.cardPayment,
        category: TxCategory.food,
        title: 'Whole Foods Market',
        subtitle: 'Virtual Card ••3971',
        amount: -86.30,
        currency: 'USD',
        date: now.subtract(const Duration(days: 14)),
      ),
    ];

    scheduledDeposits = [];

    notifications = [
      AppNotification(
        id: 'n1',
        title: 'Virtual card ready',
        body: 'Your FinEase Visa virtual card ending in 3971 is active and ready to use.',
        date: now.subtract(const Duration(hours: 2)),
      ),
      AppNotification(
        id: 'n2',
        title: 'Top up completed',
        body: '+\$1,500.00 has been added to your US Dollar account.',
        date: now.subtract(const Duration(hours: 3)),
      ),
      AppNotification(
        id: 'n3',
        title: 'Invite friends & earn \$5',
        body: 'Share your referral link and win \$5 for each friend who joins FinEase.',
        date: now.subtract(const Duration(days: 1)),
        read: true,
      ),
    ];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final data = {
      'hasSeenOnboarding': hasSeenOnboarding,
      'isAuthenticated': isAuthenticated,
      'localeCode': localeCode,
      'selectedCurrency': selectedCurrency,
      'user': user?.toJson(),
      'registeredUsers': registeredUsers.map((u) => u.toJson()).toList(),
      'balances': balances,
      'transactions': transactions.map((t) => t.toJson()).toList(),
      'cards': cards.map((c) => c.toJson()).toList(),
      'contacts': contacts.map((c) => c.toJson()).toList(),
      'scheduledDeposits': scheduledDeposits.map((d) => d.toJson()).toList(),
      'notifications': notifications.map((n) => n.toJson()).toList(),
      'notificationsEnabled': notificationsEnabled,
      'biometricsEnabled': biometricsEnabled,
    };
    await prefs.setString(_kStorageKey, jsonEncode(data));
  }

  void _loadFromJson(Map<String, dynamic> j) {
    hasSeenOnboarding = j['hasSeenOnboarding'] ?? false;
    isAuthenticated = j['isAuthenticated'] ?? false;
    localeCode = j['localeCode'] ?? 'en';
    selectedCurrency = j['selectedCurrency'] ?? 'USD';
    if (j['user'] != null) {
      user = UserProfile.fromJson(j['user'] as Map<String, dynamic>);
    }
    registeredUsers
      ..clear()
      ..addAll((j['registeredUsers'] as List? ?? [])
          .map((e) => UserProfile.fromJson(e as Map<String, dynamic>)));
    if (j['balances'] != null) {
      balances = (j['balances'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toDouble()));
    }
    transactions = (j['transactions'] as List? ?? [])
        .map((e) => AppTransaction.fromJson(e as Map<String, dynamic>))
        .toList();
    cards = (j['cards'] as List? ?? [])
        .map((e) => PaymentCard.fromJson(e as Map<String, dynamic>))
        .toList();
    contacts = (j['contacts'] as List? ?? [])
        .map((e) => Contact.fromJson(e as Map<String, dynamic>))
        .toList();
    scheduledDeposits = (j['scheduledDeposits'] as List? ?? [])
        .map((e) => ScheduledDeposit.fromJson(e as Map<String, dynamic>))
        .toList();
    notifications = (j['notifications'] as List? ?? [])
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
    notificationsEnabled = j['notificationsEnabled'] ?? true;
    biometricsEnabled = j['biometricsEnabled'] ?? false;
  }

  // ---- Navigation & session ----

  void setTab(int index) {
    if (currentTab == index) return;
    currentTab = index;
    notifyListeners();
  }

  Future<void> setLocale(String code) async {
    if (localeCode == code) return;
    localeCode = code;
    await _persist();
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    hasSeenOnboarding = true;
    await _persist();
    notifyListeners();
  }

  Future<String?> login(String email, String password) async {
    final normalized = email.trim().toLowerCase();
    final hash = UserProfile.hash(password);
    final match = registeredUsers.where(
      (u) => u.email.toLowerCase() == normalized && u.passwordHash == hash,
    );
    if (match.isEmpty) {
      return 'Invalid email or password. Try john.doe@finease.com / Password123!';
    }
    user = match.first;
    isAuthenticated = true;
    hasSeenOnboarding = true;
    currentTab = 0;
    await _persist();
    notifyListeners();
    return null;
  }

  Future<void> loginAsDemo() async {
    if (registeredUsers.isEmpty) _seedDemoData();
    user = registeredUsers.first;
    isAuthenticated = true;
    hasSeenOnboarding = true;
    currentTab = 0;
    await _persist();
    notifyListeners();
  }

  /// Finalize registration from draft fields and create a fresh wallet + virtual card.
  Future<void> completeRegistration({bool startWithStarterFunds = true}) async {
    final rng = Random();
    final accNum = List.generate(12, (_) => rng.nextInt(10)).join();
    final cardNum = '4532${List.generate(12, (_) => rng.nextInt(10)).join()}';
    final cvv = '${100 + rng.nextInt(899)}';

    final newUser = UserProfile(
      email: draftEmail.trim().isEmpty ? 'user@finease.com' : draftEmail.trim(),
      passwordHash: UserProfile.hash(draftPassword.isEmpty ? 'Password123!' : draftPassword),
      firstName: draftFirstName.trim().isEmpty ? 'John' : draftFirstName.trim(),
      lastName: draftLastName.trim().isEmpty ? 'Doe' : draftLastName.trim(),
      phone: draftPhone.trim().isEmpty ? '+1 (555) 010-2030' : draftPhone.trim(),
      country: draftCountry,
      dateOfBirth: draftDob.isEmpty ? '1996-03-18' : draftDob,
      address: draftAddress.isEmpty ? '100 Pine Street' : draftAddress,
      accountType: draftAccountType,
      accountNumber: accNum,
      passcode: draftPasscode,
      identityVerified: true,
    );

    registeredUsers.removeWhere(
      (u) => u.email.toLowerCase() == newUser.email.toLowerCase(),
    );
    registeredUsers.add(newUser);
    user = newUser;
    isAuthenticated = true;
    hasSeenOnboarding = true;
    currentTab = 0;

    if (!startWithStarterFunds) {
      balances = {for (final c in Currency.all) c.code: 0.0};
      transactions = [];
    } else {
      balances = {
        'USD': 250.00,
        'EUR': 0.0,
        'GBP': 0.0,
        'JPY': 0.0,
        'CHF': 0.0,
        'CAD': 0.0,
      };
      transactions = [
        AppTransaction(
          id: _uuid.v4(),
          type: TxType.topUp,
          category: TxCategory.topUps,
          title: 'Welcome Bonus',
          subtitle: 'FinEase Starter Credit',
          amount: 250.00,
          currency: 'USD',
          date: DateTime.now(),
        ),
      ];
    }

    cards = [
      PaymentCard(
        id: _uuid.v4(),
        kind: CardKind.virtual,
        holder: newUser.fullName,
        number: cardNum,
        expiry: '08/29',
        cvv: cvv,
        status: CardStatus.active,
        monthlyLimit: 5000,
      ),
    ];

    notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Welcome to FinEase, ${newUser.firstName}!',
        body: 'Your account and virtual Visa card are ready to use.',
        date: DateTime.now(),
      ),
    );

    await _persist();
    notifyListeners();
  }

  Future<void> logout() async {
    isAuthenticated = false;
    currentTab = 0;
    await _persist();
    notifyListeners();
  }

  Future<void> resetDemoData() async {
    _seedDemoData();
    hasSeenOnboarding = true;
    isAuthenticated = true;
    currentTab = 0;
    await _persist();
    notifyListeners();
  }

  // ---- Currency & Balance operations ----

  Future<void> selectCurrency(String code) async {
    selectedCurrency = code;
    await _persist();
    notifyListeners();
  }

  Future<AppTransaction> topUp({
    required double amount,
    required String currency,
    required String methodLabel,
  }) async {
    balances[currency] = (balances[currency] ?? 0) + amount;
    final tx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.topUp,
      category: TxCategory.topUps,
      title: 'Top up account',
      subtitle: methodLabel,
      amount: amount,
      currency: currency,
      date: DateTime.now(),
    );
    transactions.insert(0, tx);
    notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Account topped up',
        body: '+${Currency.byCode(currency).symbol}${amount.toStringAsFixed(2)} via $methodLabel',
        date: DateTime.now(),
      ),
    );
    await _persist();
    notifyListeners();
    return tx;
  }

  Future<AppTransaction?> sendTransfer({
    required String recipientName,
    required String recipientAccount,
    required double amount,
    required String currency,
    String? note,
    bool isOwnTransfer = false,
  }) async {
    final available = balances[currency] ?? 0;
    if (amount <= 0 || amount > available) return null;

    balances[currency] = available - amount;
    final tx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.transferOut,
      category: TxCategory.transfers,
      title: recipientName,
      subtitle: isOwnTransfer ? 'Own transfer • $recipientAccount' : 'Standard transfer',
      amount: -amount,
      currency: currency,
      date: DateTime.now(),
      note: note,
    );
    transactions.insert(0, tx);

    // Save recipient to contacts if new
    if (!isOwnTransfer &&
        !contacts.any((c) => c.accountNumber == recipientAccount)) {
      contacts.insert(
        0,
        Contact(
          id: _uuid.v4(),
          name: recipientName,
          accountNumber: recipientAccount,
          bank: 'FinEase Bank',
        ),
      );
    }

    notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Transfer sent',
        body:
            '${Currency.byCode(currency).symbol}${amount.toStringAsFixed(2)} sent to $recipientName',
        date: DateTime.now(),
      ),
    );
    await _persist();
    notifyListeners();
    return tx;
  }

  Future<AppTransaction?> exchangeCurrency({
    required String fromCode,
    required String toCode,
    required double fromAmount,
  }) async {
    final available = balances[fromCode] ?? 0;
    if (fromAmount <= 0 || fromAmount > available || fromCode == toCode) {
      return null;
    }
    final rate = Currency.rate(fromCode, toCode);
    final toAmount = double.parse((fromAmount * rate).toStringAsFixed(2));

    balances[fromCode] = available - fromAmount;
    balances[toCode] = (balances[toCode] ?? 0) + toAmount;

    final now = DateTime.now();
    final outTx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.exchange,
      category: TxCategory.exchange,
      title: '$fromCode → $toCode',
      subtitle: 'Rate: 1 $fromCode = ${rate.toStringAsFixed(4)} $toCode',
      amount: -fromAmount,
      currency: fromCode,
      date: now,
    );
    final inTx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.exchange,
      category: TxCategory.exchange,
      title: '$fromCode → $toCode',
      subtitle: 'Converted from $fromCode',
      amount: toAmount,
      currency: toCode,
      date: now,
    );
    transactions.insert(0, inTx);
    transactions.insert(0, outTx);

    notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Currency exchanged',
        body:
            'Converted ${Currency.byCode(fromCode).symbol}${fromAmount.toStringAsFixed(2)} to ${Currency.byCode(toCode).symbol}${toAmount.toStringAsFixed(2)}',
        date: now,
      ),
    );
    await _persist();
    notifyListeners();
    return outTx;
  }

  // ---- Cards ----

  Future<void> toggleFreezeCard(String cardId) async {
    final idx = cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return;
    final current = cards[idx];
    cards[idx] = current.copyWith(
      status: current.isFrozen ? CardStatus.active : CardStatus.frozen,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> updateCardLimit(String cardId, double newLimit) async {
    final idx = cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return;
    cards[idx] = cards[idx].copyWith(monthlyLimit: newLimit);
    await _persist();
    notifyListeners();
  }

  Future<void> updateCardSettings(
    String cardId, {
    bool? onlinePayments,
    bool? contactless,
    bool? atmWithdrawals,
  }) async {
    final idx = cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return;
    cards[idx] = cards[idx].copyWith(
      onlinePayments: onlinePayments,
      contactless: contactless,
      atmWithdrawals: atmWithdrawals,
    );
    await _persist();
    notifyListeners();
  }

  Future<PaymentCard> orderPhysicalCard({required String deliveryAddress}) async {
    final rng = Random();
    final numStr = '4916${List.generate(12, (_) => rng.nextInt(10)).join()}';
    final card = PaymentCard(
      id: _uuid.v4(),
      kind: CardKind.physical,
      holder: user?.fullName ?? 'John Doe',
      number: numStr,
      expiry: '06/29',
      cvv: '${100 + rng.nextInt(899)}',
      status: CardStatus.active,
      monthlyLimit: 10000,
      deliveryAddress: deliveryAddress,
    );
    cards.add(card);
    notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Physical card ordered',
        body: 'Your physical FinEase Visa card is on the way to $deliveryAddress.',
        date: DateTime.now(),
      ),
    );
    await _persist();
    notifyListeners();
    return card;
  }

  Future<PaymentCard> createVirtualCard() async {
    final rng = Random();
    final numStr = '4532${List.generate(12, (_) => rng.nextInt(10)).join()}';
    final card = PaymentCard(
      id: _uuid.v4(),
      kind: CardKind.virtual,
      holder: user?.fullName ?? 'John Doe',
      number: numStr,
      expiry: '09/29',
      cvv: '${100 + rng.nextInt(899)}',
      status: CardStatus.active,
      monthlyLimit: 3000,
    );
    cards.add(card);
    await _persist();
    notifyListeners();
    return card;
  }

  Future<void> deleteCard(String cardId) async {
    cards.removeWhere((c) => c.id == cardId);
    await _persist();
    notifyListeners();
  }

  // ---- Scheduled deposits & notifications & profile ----

  Future<void> addScheduledDeposit({
    required double amount,
    required String currency,
    required String frequency,
    required int dayOfMonth,
    required String goalName,
  }) async {
    scheduledDeposits.add(
      ScheduledDeposit(
        id: _uuid.v4(),
        amount: amount,
        currency: currency,
        frequency: frequency,
        dayOfMonth: dayOfMonth,
        goalName: goalName,
      ),
    );
    notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Auto-savings scheduled',
        body:
            '${Currency.byCode(currency).symbol}${amount.toStringAsFixed(0)} $frequency for "$goalName".',
        date: DateTime.now(),
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> toggleScheduledDeposit(String id) async {
    final idx = scheduledDeposits.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    scheduledDeposits[idx] =
        scheduledDeposits[idx].copyWith(active: !scheduledDeposits[idx].active);
    await _persist();
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    notifications = notifications.map((n) => n.copyWith(read: true)).toList();
    await _persist();
    notifyListeners();
  }

  Future<void> updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
    String? country,
    String? address,
    String? city,
    String? passcode,
  }) async {
    if (user == null) return;
    user = user!.copyWith(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      country: country,
      address: address,
      city: city,
      passcode: passcode,
    );
    final idx = registeredUsers.indexWhere(
      (u) => u.email.toLowerCase() == user!.email.toLowerCase(),
    );
    if (idx >= 0) registeredUsers[idx] = user!;
    await _persist();
    notifyListeners();
  }

  Future<void> setPreferences({bool? notifications, bool? biometrics}) async {
    if (notifications != null) notificationsEnabled = notifications;
    if (biometrics != null) biometricsEnabled = biometrics;
    await _persist();
    notifyListeners();
  }

  // ---- Analytics helpers ----

  double totalSpent(String currency) => transactions
      .where((t) => t.currency == currency && t.amount < 0)
      .fold(0.0, (sum, t) => sum + t.amount.abs());

  double totalIncome(String currency) => transactions
      .where((t) => t.currency == currency && t.amount > 0)
      .fold(0.0, (sum, t) => sum + t.amount);

  Map<TxCategory, double> spendingByCategory(String currency) {
    final map = <TxCategory, double>{};
    for (final t in transactions) {
      if (t.currency == currency && t.amount < 0) {
        map[t.category] = (map[t.category] ?? 0) + t.amount.abs();
      }
    }
    return map;
  }

  bool verifyPasscode(String code) {
    final expected = user?.passcode ?? '1234';
    return code == expected;
  }
}
