import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/money/money.dart';
import '../core/security/password_hasher.dart';
import '../features/wallet/transaction_filter.dart';
import '../services/algeria_bills_service.dart';
import '../services/biometric_auth_service.dart';
import '../services/card_tokenization_service.dart';
import '../services/contactless_service.dart';
import '../services/deposit_service.dart';
import '../services/kyc_service.dart';
import '../services/media_picker_service.dart';
import '../services/otp_service.dart';
import '../services/p2p_directory_service.dart';
import '../services/phone_topup_service.dart';
import '../services/secret_storage.dart';
import '../services/subscription_service.dart';
import '../services/wallet_ledger_service.dart';
import 'models.dart';
import 'state_migration.dart';

export '../features/wallet/transaction_filter.dart'
    show TransactionFilter, TxDateRangeFilter, TxDirectionFilter;
export '../services/algeria_bills_service.dart'
    show
        AlgeriaBillsService,
        CcpAccountInfo,
        MockAlgeriaBillsService,
        TelecomServiceType,
        TelecomSubscriberInfo;
export '../services/card_tokenization_service.dart'
    show
        CardTokenizationService,
        MockCardTokenizationService,
        TokenizedCardResult;
export '../services/contactless_service.dart'
    show ContactlessAuthResult, ContactlessService, MockContactlessService;
export '../services/deposit_service.dart' show DepositService, MockDepositService;
export '../services/phone_topup_service.dart'
    show MobileOperator, MobileOperatorX, MockPhoneTopUpService, PhoneTopUpService;
export '../services/subscription_service.dart'
    show MockSubscriptionService, SubscriptionService;
export 'models.dart'
    show
        AppNotification,
        CardKind,
        CardNetwork,
        CardOrderStatus,
        CardStatus,
        DepositMethod,
        DepositRequest,
        DepositStatus,
        KycDocumentType,
        KycStatus,
        KycSubmission,
        PaymentCard,
        PinVerifyResult,
        ScheduledDeposit,
        SubscriptionCycle,
        SubscriptionPaymentRecord,
        SubscriptionStatus,
        UserSubscription;
export '../services/media_picker_service.dart'
    show MediaPickerService, MediaSource, PickedMedia;
export '../services/otp_service.dart' show OtpChallenge, OtpService, OtpVerifyResult;
export '../services/p2p_directory_service.dart'
    show FineaseQrPayload, P2pDirectoryService, RecipientLookupResult;

/// Central state store for FinEase.
///
/// - Stores all money in integer minor units (centimes).
/// - Isolates balances, transactions, cards, contacts, scheduled deposits, KYC
///   submissions, deposits, subscriptions, and notifications per user (`_vaultsByUserId[user.id]`).
/// - Delegates balance-changing operations to [WalletLedgerService] (backed by
///   [MockWalletLedgerService] in Demo mode; swappable for a real backend).
/// - Stores password & 6-digit PIN PBKDF2 hashes only in [SecretStorage], never in
///   plaintext SharedPreferences, and never stores full card numbers or CVV.
class AppStore extends ChangeNotifier {
  static const _uuid = Uuid();
  static const _demoUserId = 'usr_demo_john';

  static const int pinLength = 6;
  static const int maxPinAttempts = 3;
  static const Duration pinLockDuration = Duration(minutes: 5);
  static const int defaultAutoLogoutMinutes = 5;
  static const int defaultTapLimitCentimes = 1000000; // 10,000.00 DZD
  static const int defaultTapPinThresholdCentimes = 300000; // 3,000.00 DZD

  final WalletLedgerService _ledger;
  final SecretStorage _secrets;
  final OtpService _otpService;
  final BiometricAuthService _biometrics;
  final KycService _kycService;
  final P2pDirectoryService _directory;
  final AlgeriaBillsService _billsService;
  final PhoneTopUpService _phoneTopUpService;
  final DepositService _depositService;
  final CardTokenizationService _cardTokenization;
  final SubscriptionService _subscriptionService;
  final ContactlessService _contactlessService;
  final MediaPickerService mediaPicker;
  final DateTime Function() _now;

  AppStore({
    WalletLedgerService? ledger,
    SecretStorage? secrets,
    OtpService? otpService,
    BiometricAuthService? biometrics,
    KycService? kycService,
    P2pDirectoryService? directory,
    AlgeriaBillsService? billsService,
    PhoneTopUpService? phoneTopUpService,
    DepositService? depositService,
    CardTokenizationService? cardTokenization,
    SubscriptionService? subscriptionService,
    ContactlessService? contactlessService,
    MediaPickerService? mediaPicker,
    DateTime Function()? now,
  })  : _ledger = ledger ?? MockWalletLedgerService(),
        _secrets = secrets ?? SecureSecretStorage(),
        _otpService = otpService ?? MockOtpService(now: now),
        _biometrics = biometrics ?? const MockBiometricAuthService(),
        _kycService = kycService ?? MockKycService(now: now),
        _directory = directory ?? const MockP2pDirectoryService(),
        _billsService = billsService ?? const MockAlgeriaBillsService(),
        _phoneTopUpService = phoneTopUpService ?? const MockPhoneTopUpService(),
        _depositService = depositService ?? MockDepositService(now: now),
        _cardTokenization =
            cardTokenization ?? MockCardTokenizationService(now: now),
        _subscriptionService =
            subscriptionService ?? const MockSubscriptionService(),
        _contactlessService =
            contactlessService ?? const MockContactlessService(),
        mediaPicker = mediaPicker ?? ImagePickerMediaService(),
        _now = now ?? DateTime.now;

  bool get isDemoLedger => _ledger.isDemo;
  bool get isDemoOtp => _otpService.isDemo;
  bool get isDemoBiometrics => _biometrics.isDemo;
  bool get isDemoKyc => _kycService.isDemo;
  bool get isDemoCardTokenization => _cardTokenization.isDemo;
  bool get isDemoContactless => _contactlessService.isDemo;

  bool _initialized = false;
  bool get initialized => _initialized;

  bool hasSeenOnboarding = false;
  bool isAuthenticated = false;
  int currentTab = 0; // 0: Home, 1: Cards, 2: Transfers, 3: Insights, 4: Profile
  String localeCode = 'en'; // 'en' | 'ar'

  UserProfile? user;
  final List<UserProfile> registeredUsers = [];
  final Map<String, UserVault> _vaultsByUserId = {};

  bool notificationsEnabled = true;
  bool biometricsEnabled = false;
  bool balanceHidden = false;
  int autoLogoutMinutes = defaultAutoLogoutMinutes; // 0 = disabled
  int tapToPayLimitCentimes = defaultTapLimitCentimes;
  int tapToPayPinThresholdCentimes = defaultTapPinThresholdCentimes;
  bool sessionTimedOut = false;

  DateTime? _lastActivityAt;
  Timer? _inactivityTimer;

  // Draft registration state while walking through sign-up wizard
  String draftEmail = '';
  String draftAccountType = 'personal';
  String draftCountry = 'Algeria';
  String draftPhone = '';
  String draftPassword = '';
  String draftFirstName = '';
  String draftLastName = '';
  String draftDob = '';
  String draftAddress = '';
  String draftPasscode = '';

  UserVault? get _activeVault {
    final u = user;
    if (!isAuthenticated || u == null) return null;
    return _vaultsByUserId.putIfAbsent(u.id, () => UserVault());
  }

  String get selectedCurrency => _activeVault?.selectedCurrency ?? 'USD';

  Map<String, int> get balancesCentimes =>
      Map.unmodifiable(_activeVault?.balancesCentimes ?? const {});

  int get currentBalanceCentimes =>
      _activeVault?.balancesCentimes[selectedCurrency] ?? 0;

  Currency get currencyObj => Currency.byCode(selectedCurrency);

  List<AppTransaction> get transactions =>
      List.unmodifiable(_activeVault?.transactions ?? const []);

  List<PaymentCard> get cards =>
      List.unmodifiable(_activeVault?.cards ?? const []);

  List<Contact> get contacts =>
      List.unmodifiable(_activeVault?.contacts ?? const []);

  List<ScheduledDeposit> get scheduledDeposits =>
      List.unmodifiable(_activeVault?.scheduledDeposits ?? const []);

  List<AppNotification> get notifications =>
      List.unmodifiable(_activeVault?.notifications ?? const []);

  int get unreadNotificationCount =>
      notifications.where((n) => !n.read).length;

  List<AppTransaction> get currentCurrencyTransactions =>
      transactions.where((t) => t.currency == selectedCurrency).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  List<AppTransaction> get allTransactionsSorted =>
      [...transactions]..sort((a, b) => b.date.compareTo(a.date));

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final rawV2 = prefs.getString(StateMigration.v2StorageKey);
    if (rawV2 != null && rawV2.isNotEmpty) {
      try {
        _loadFromV2Json(jsonDecode(rawV2) as Map<String, dynamic>);
      } catch (_) {
        await _seedDemoData();
      }
    } else {
      final rawV1 = prefs.getString(StateMigration.v1StorageKey);
      if (rawV1 != null && rawV1.isNotEmpty) {
        try {
          final v1Map = jsonDecode(rawV1) as Map<String, dynamic>;
          final v2Map = await StateMigration.migrateV1ToV2(
            v1: v1Map,
            secrets: _secrets,
          );
          _loadFromV2Json(v2Map);
          await _persist();
          // Delete legacy v1 key so no plaintext secrets/PAN/CVV remain on disk
          await prefs.remove(StateMigration.v1StorageKey);
        } catch (_) {
          await _seedDemoData();
        }
      } else {
        await _seedDemoData();
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _seedDemoData() async {
    const demoUser = UserProfile(
      id: _demoUserId,
      email: 'john.doe@finease.com',
      firstName: 'John',
      lastName: 'Doe',
      phone: '+213 555 23 45 67',
      country: 'Algeria',
      dateOfBirth: '1994-05-14',
      address: '420 Market Street, Apt 12B',
      city: 'Algiers',
      postalCode: '16000',
      accountType: 'personal',
      accountNumber: '167894264852',
      identityVerified: true,
      requiresPinReset: false,
    );

    await _secrets.write(
      StateMigration.passwordSecretKey(demoUser.id),
      PasswordHasher.hash('Password123!'),
    );
    await _secrets.write(
      StateMigration.pinSecretKey(demoUser.id),
      PasswordHasher.hash('123456'),
    );

    registeredUsers
      ..clear()
      ..add(demoUser);
    user = demoUser;

    final now = DateTime.now();
    final demoVault = UserVault(
      selectedCurrency: 'USD',
      balancesCentimes: {
        'USD': 245000, // $2,450.00
        'EUR': 64050, // €640.50
        'DZD': 4500000, // 45,000.00 DZD
        'GBP': 31000, // £310.00
        'JPY': 1850000, // ¥18,500.00
        'CHF': 0,
        'CAD': 0,
      },
      contacts: [
        const Contact(
          id: 'c1',
          name: 'Kristin Watson',
          accountNumber: '851593578426',
          bank: 'Finease Demo',
        ),
        const Contact(
          id: 'c2',
          name: 'Darrell Steward',
          accountNumber: '492018374651',
          bank: 'Finease Demo',
        ),
        const Contact(
          id: 'c3',
          name: 'Savannah Nguyen',
          accountNumber: '738291046528',
          bank: 'Finease Demo',
        ),
        const Contact(
          id: 'c4',
          name: 'Devon Lane',
          accountNumber: '619482735109',
          bank: 'Finease Demo',
        ),
        const Contact(
          id: 'c5',
          name: 'Eleanor Pena',
          accountNumber: '309481726450',
          bank: 'Finease Demo',
        ),
      ],
      cards: [
        const PaymentCard(
          id: 'card_virtual_1',
          kind: CardKind.virtual,
          holder: 'John Doe',
          token: 'tok_fin_demo_3971',
          last4: '3971',
          expiry: '05/27',
          status: CardStatus.active,
          monthlyLimitCentimes: 500000, // $5,000.00
          spentThisMonthCentimes: 124850, // $1,248.50
          onlinePayments: true,
          contactless: true,
          atmWithdrawals: false,
        ),
      ],
      transactions: [
        AppTransaction(
          id: 'tx_1',
          type: TxType.topUp,
          category: TxCategory.topUps,
          title: 'Card Top Up',
          subtitle: 'Demo Card •••• 4242',
          amountCentimes: 150000,
          currency: 'USD',
          date: now.subtract(const Duration(hours: 3)),
        ),
        AppTransaction(
          id: 'tx_2',
          type: TxType.transferOut,
          category: TxCategory.transfers,
          title: 'Kristin Watson',
          subtitle: 'Standard transfer',
          amountCentimes: -12000,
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
          amountCentimes: -1475,
          currency: 'USD',
          date: now.subtract(const Duration(days: 2)),
        ),
        AppTransaction(
          id: 'tx_4',
          type: TxType.cardPayment,
          category: TxCategory.shopping,
          title: 'Tech Store',
          subtitle: 'Virtual Card ••3971',
          amountCentimes: -24900,
          currency: 'USD',
          date: now.subtract(const Duration(days: 4)),
        ),
        AppTransaction(
          id: 'tx_5',
          type: TxType.cardPayment,
          category: TxCategory.transport,
          title: 'Yassir Trip',
          subtitle: 'Virtual Card ••3971',
          amountCentimes: -3240,
          currency: 'USD',
          date: now.subtract(const Duration(days: 5)),
        ),
        AppTransaction(
          id: 'tx_6',
          type: TxType.cardPayment,
          category: TxCategory.bills,
          title: 'Music Subscription',
          subtitle: 'Recurring subscription',
          amountCentimes: -1699,
          currency: 'USD',
          date: now.subtract(const Duration(days: 7)),
        ),
        AppTransaction(
          id: 'tx_7',
          type: TxType.transferIn,
          category: TxCategory.transfers,
          title: 'Darrell Steward',
          subtitle: 'Incoming transfer',
          amountCentimes: 42000,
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
          amountCentimes: -20000,
          currency: 'USD',
          date: now.subtract(const Duration(days: 11)),
        ),
        AppTransaction(
          id: 'tx_9',
          type: TxType.exchange,
          category: TxCategory.exchange,
          title: 'USD → EUR',
          subtitle: 'Currency exchange',
          amountCentimes: 17000,
          currency: 'EUR',
          date: now.subtract(const Duration(days: 11)),
        ),
        AppTransaction(
          id: 'tx_10',
          type: TxType.cardPayment,
          category: TxCategory.food,
          title: 'Supermarket',
          subtitle: 'Virtual Card ••3971',
          amountCentimes: -8630,
          currency: 'USD',
          date: now.subtract(const Duration(days: 14)),
        ),
      ],
      scheduledDeposits: [],
      notifications: [
        AppNotification(
          id: 'n1',
          title: 'Virtual card ready',
          body: 'Your Finease virtual card ending in 3971 is active and ready to use.',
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
      ],
    );

    _vaultsByUserId
      ..clear()
      ..[demoUser.id] = demoVault;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final data = {
      'schemaVersion': StateMigration.currentSchemaVersion,
      'hasSeenOnboarding': hasSeenOnboarding,
      'isAuthenticated': isAuthenticated,
      'localeCode': localeCode,
      'activeUserId': user?.id,
      'registeredUsers': registeredUsers.map((u) => u.toJson()).toList(),
      'vaultsByUserId': _vaultsByUserId.map((k, v) => MapEntry(k, v.toJson())),
      'notificationsEnabled': notificationsEnabled,
      'biometricsEnabled': biometricsEnabled,
      'balanceHidden': balanceHidden,
      'autoLogoutMinutes': autoLogoutMinutes,
      'tapToPayLimitCentimes': tapToPayLimitCentimes,
      'tapToPayPinThresholdCentimes': tapToPayPinThresholdCentimes,
    };
    await prefs.setString(StateMigration.v2StorageKey, jsonEncode(data));
  }

  void _loadFromV2Json(Map<String, dynamic> j) {
    hasSeenOnboarding = (j['hasSeenOnboarding'] as bool?) ?? false;
    isAuthenticated = (j['isAuthenticated'] as bool?) ?? false;
    localeCode = (j['localeCode'] as String?) ?? 'en';

    registeredUsers
      ..clear()
      ..addAll(
        (j['registeredUsers'] as List? ?? [])
            .map((e) => UserProfile.fromJson(e as Map<String, dynamic>)),
      );

    _vaultsByUserId.clear();
    final rawVaults = j['vaultsByUserId'] as Map<String, dynamic>? ?? {};
    for (final entry in rawVaults.entries) {
      _vaultsByUserId[entry.key] =
          UserVault.fromJson(entry.value as Map<String, dynamic>);
    }

    final activeUserId = j['activeUserId'] as String?;
    if (activeUserId != null) {
      user = registeredUsers.where((u) => u.id == activeUserId).firstOrNull;
    } else {
      user = null;
    }
    if (user == null) {
      isAuthenticated = false;
    }

    notificationsEnabled = (j['notificationsEnabled'] as bool?) ?? true;
    biometricsEnabled = (j['biometricsEnabled'] as bool?) ?? false;
    balanceHidden = (j['balanceHidden'] as bool?) ?? false;
    autoLogoutMinutes =
        (j['autoLogoutMinutes'] as num?)?.toInt() ?? defaultAutoLogoutMinutes;
    tapToPayLimitCentimes =
        (j['tapToPayLimitCentimes'] as num?)?.toInt() ?? defaultTapLimitCentimes;
    tapToPayPinThresholdCentimes =
        (j['tapToPayPinThresholdCentimes'] as num?)?.toInt() ??
            defaultTapPinThresholdCentimes;
    if (isAuthenticated) {
      recordUserActivity();
    }
  }

  // ---- Navigation & session ----

  Future<void> toggleBalanceHidden() => setBalanceHidden(!balanceHidden);

  Future<void> setBalanceHidden(bool hidden) async {
    if (balanceHidden == hidden) return;
    balanceHidden = hidden;
    await _persist();
    notifyListeners();
  }

  /// Filters the active user's transactions using [filter] and the store clock.
  List<AppTransaction> filterTransactions(TransactionFilter filter) =>
      filter.apply(transactions, now: _now());

  void setTab(int index) {
    if (currentTab == index) return;
    currentTab = index;
    recordUserActivity();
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
    final candidate = registeredUsers
        .where((u) => u.email.toLowerCase() == normalized)
        .firstOrNull;
    if (candidate == null) {
      return 'Invalid email or password.';
    }

    final storedHash =
        await _secrets.read(StateMigration.passwordSecretKey(candidate.id));
    if (storedHash == null || !PasswordHasher.verify(password, storedHash)) {
      return 'Invalid email or password.';
    }

    user = candidate;
    _vaultsByUserId.putIfAbsent(candidate.id, () => UserVault());
    isAuthenticated = true;
    hasSeenOnboarding = true;
    sessionTimedOut = false;
    currentTab = 0;
    recordUserActivity();
    await _persist();
    notifyListeners();
    return null;
  }

  /// Sends a mock SMS OTP (behind [OtpService]) to a registered user's phone.
  ///
  /// Returns `null` if no registered user matches [rawPhone].
  Future<OtpChallenge?> requestPhoneLoginOtp(String rawPhone) async {
    if (!OtpService.isValidPhone(rawPhone)) return null;
    final normalized = OtpService.normalizePhone(rawPhone);
    final candidate = registeredUsers
        .where((u) => OtpService.normalizePhone(u.phone) == normalized)
        .firstOrNull;
    if (candidate == null) return null;
    return _otpService.sendOtp(normalized);
  }

  /// Completes phone + OTP login after verifying [code] against [challengeId].
  ///
  /// Returns `null` on success, or an error code (`'otp_invalid'`, `'otp_expired'`,
  /// `'otp_too_many'`, `'phone_not_found'`).
  Future<String?> verifyPhoneLoginOtp({
    required String rawPhone,
    required String challengeId,
    required String code,
  }) async {
    final normalized = OtpService.normalizePhone(rawPhone);
    final candidate = registeredUsers
        .where((u) => OtpService.normalizePhone(u.phone) == normalized)
        .firstOrNull;
    if (candidate == null) {
      return 'phone_not_found';
    }

    final verify = await _otpService.verifyOtp(
      challengeId: challengeId,
      code: code,
    );
    if (!verify.success) {
      switch (verify.errorCode) {
        case 'expired':
          return 'otp_expired';
        case 'too_many_attempts':
          return 'otp_too_many';
        default:
          return 'otp_invalid';
      }
    }

    user = candidate;
    _vaultsByUserId.putIfAbsent(candidate.id, () => UserVault());
    isAuthenticated = true;
    hasSeenOnboarding = true;
    sessionTimedOut = false;
    currentTab = 0;
    recordUserActivity();
    await _persist();
    notifyListeners();
    return null;
  }

  Future<void> loginAsDemo() async {
    if (!registeredUsers.any((u) => u.id == _demoUserId)) {
      await _seedDemoData();
    }
    user = registeredUsers.firstWhere((u) => u.id == _demoUserId);
    isAuthenticated = true;
    hasSeenOnboarding = true;
    sessionTimedOut = false;
    currentTab = 0;
    recordUserActivity();
    await _persist();
    notifyListeners();
  }

  /// Finalize registration from draft fields and create an isolated per-user vault
  /// and tokenized virtual card (never storing full PAN or CVV).
  Future<void> completeRegistration({bool startWithStarterFunds = true}) async {
    final rng = Random.secure();
    final accNum = List.generate(12, (_) => rng.nextInt(10)).join();
    final last4 = List.generate(4, (_) => rng.nextInt(10)).join();
    final userId = 'usr_${_uuid.v4()}';
    final hasValidPin = RegExp(r'^\d{6}$').hasMatch(draftPasscode);

    final newUser = UserProfile(
      id: userId,
      email: draftEmail.trim().isEmpty ? 'user@finease.com' : draftEmail.trim(),
      firstName: draftFirstName.trim().isEmpty ? 'User' : draftFirstName.trim(),
      lastName: draftLastName.trim().isEmpty ? 'Demo' : draftLastName.trim(),
      phone: draftPhone.trim().isEmpty ? '+213 550 00 00 00' : draftPhone.trim(),
      country: draftCountry,
      dateOfBirth: draftDob.isEmpty ? '1996-03-18' : draftDob,
      address: draftAddress.isEmpty ? 'Algiers, Algeria' : draftAddress,
      accountType: draftAccountType,
      accountNumber: accNum,
      identityVerified: false, // Must complete KYC
      requiresPinReset: !hasValidPin,
    );

    final pwd = draftPassword.isEmpty ? 'Password123!' : draftPassword;
    await _secrets.write(
      StateMigration.passwordSecretKey(userId),
      PasswordHasher.hash(pwd),
    );
    if (hasValidPin) {
      await _secrets.write(
        StateMigration.pinSecretKey(userId),
        PasswordHasher.hash(draftPasscode),
      );
    }

    registeredUsers.removeWhere(
      (u) => u.email.toLowerCase() == newUser.email.toLowerCase(),
    );
    registeredUsers.add(newUser);

    final initialBalances = {for (final c in Currency.all) c.code: 0};
    final initialTxs = <AppTransaction>[];
    if (startWithStarterFunds) {
      initialBalances['USD'] = 25000; // $250.00 demo credit
      initialTxs.add(
        AppTransaction(
          id: _uuid.v4(),
          type: TxType.topUp,
          category: TxCategory.topUps,
          title: 'Welcome Bonus (Demo)',
          subtitle: 'Finease Starter Credit',
          amountCentimes: 25000,
          currency: 'USD',
          date: DateTime.now(),
        ),
      );
    }

    final newVault = UserVault(
      selectedCurrency: 'USD',
      balancesCentimes: initialBalances,
      transactions: initialTxs,
      cards: [
        PaymentCard(
          id: _uuid.v4(),
          kind: CardKind.virtual,
          holder: newUser.fullName,
          token: 'tok_fin_${_uuid.v4()}',
          last4: last4,
          expiry: '08/29',
          status: CardStatus.active,
          monthlyLimitCentimes: 500000,
        ),
      ],
      notifications: [
        AppNotification(
          id: _uuid.v4(),
          title: 'Welcome to FinEase, ${newUser.firstName}!',
          body: 'Your account and tokenized virtual card are ready to use.',
          date: DateTime.now(),
        ),
      ],
    );

    _vaultsByUserId[userId] = newVault;
    user = newUser;
    isAuthenticated = true;
    hasSeenOnboarding = true;
    sessionTimedOut = false;
    currentTab = 0;

    // Clear sensitive draft secrets from memory
    draftPassword = '';
    draftPasscode = '';

    recordUserActivity();
    await _persist();
    notifyListeners();
  }

  Future<void> logout({bool timedOut = false}) async {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _lastActivityAt = null;
    isAuthenticated = false;
    user = null;
    currentTab = 0;
    sessionTimedOut = timedOut;
    await _persist();
    notifyListeners();
  }

  void clearSessionTimedOut() {
    if (!sessionTimedOut) return;
    sessionTimedOut = false;
    notifyListeners();
  }

  Future<void> resetDemoData() async {
    await _seedDemoData();
    hasSeenOnboarding = true;
    isAuthenticated = true;
    sessionTimedOut = false;
    currentTab = 0;
    recordUserActivity();
    await _persist();
    notifyListeners();
  }

  // ---- Auto-logout inactivity management ----

  /// Records user interaction and resets the inactivity auto-logout timer.
  void recordUserActivity() {
    if (!isAuthenticated) return;
    _lastActivityAt = _now();
    _scheduleInactivityTimer();
  }

  void _scheduleInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    if (!isAuthenticated || autoLogoutMinutes <= 0) return;
    _inactivityTimer = Timer(Duration(minutes: autoLogoutMinutes), () {
      checkInactivityTimeout();
    });
  }

  /// Checks whether the session has exceeded [autoLogoutMinutes] of inactivity
  /// (e.g. after returning from background or when the timer fires).
  Future<bool> checkInactivityTimeout() async {
    if (!isAuthenticated || autoLogoutMinutes <= 0 || _lastActivityAt == null) {
      return false;
    }
    final elapsed = _now().difference(_lastActivityAt!);
    if (elapsed >= Duration(minutes: autoLogoutMinutes)) {
      await logout(timedOut: true);
      return true;
    }
    return false;
  }

  Future<void> setAutoLogoutMinutes(int minutes) async {
    if (minutes < 0) return;
    autoLogoutMinutes = minutes;
    if (isAuthenticated) {
      recordUserActivity();
    }
    await _persist();
    notifyListeners();
  }

  // ---- 6-digit PIN management & 3-attempt lockout (PBKDF2 in SecretStorage) ----

  bool get requiresPinReset => user?.requiresPinReset ?? false;

  bool get isPinLocked {
    final until = user?.pinLockedUntil;
    if (until == null) return false;
    return _now().isBefore(until);
  }

  Duration get pinLockRemaining {
    final until = user?.pinLockedUntil;
    if (until == null) return Duration.zero;
    final diff = until.difference(_now());
    return diff.isNegative ? Duration.zero : diff;
  }

  void _replaceActiveUser(UserProfile updated) {
    user = updated;
    final idx = registeredUsers.indexWhere((x) => x.id == updated.id);
    if (idx >= 0) registeredUsers[idx] = updated;
  }

  /// Verifies a 6-digit transaction PIN with 3-attempt lockout protection.
  /// Never logs or exposes the PIN.
  Future<PinVerifyResult> verifyPinDetailed(String pin) async {
    var u = user;
    if (u == null) {
      return const PinVerifyResult(
        success: false,
        errorCode: 'unauthenticated',
      );
    }

    // Check active lockout; auto-clear if lock window has elapsed
    if (u.pinLockedUntil != null) {
      if (_now().isBefore(u.pinLockedUntil!)) {
        return PinVerifyResult(
          success: false,
          locked: true,
          attemptsRemaining: 0,
          lockRemaining: u.pinLockedUntil!.difference(_now()),
          errorCode: 'locked',
        );
      }
      u = u.copyWith(failedPinAttempts: 0, clearPinLock: true);
      _replaceActiveUser(u);
    }

    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      return PinVerifyResult(
        success: false,
        attemptsRemaining: maxPinAttempts - u.failedPinAttempts,
        errorCode: 'invalid_length',
      );
    }

    final hash = await _secrets.read(StateMigration.pinSecretKey(u.id));
    final matched =
        hash != null && hash.isNotEmpty && PasswordHasher.verify(pin, hash);
    if (matched) {
      if (u.failedPinAttempts != 0 || u.pinLockedUntil != null) {
        _replaceActiveUser(
          u.copyWith(failedPinAttempts: 0, clearPinLock: true),
        );
        await _persist();
        notifyListeners();
      }
      return const PinVerifyResult(
        success: true,
        attemptsRemaining: maxPinAttempts,
      );
    }

    final nextFailed = u.failedPinAttempts + 1;
    if (nextFailed >= maxPinAttempts) {
      final lockUntil = _now().add(pinLockDuration);
      _replaceActiveUser(
        u.copyWith(
          failedPinAttempts: nextFailed,
          pinLockedUntil: lockUntil,
        ),
      );
      await _persist();
      notifyListeners();
      return PinVerifyResult(
        success: false,
        locked: true,
        attemptsRemaining: 0,
        lockRemaining: pinLockDuration,
        errorCode: 'locked',
      );
    }

    _replaceActiveUser(u.copyWith(failedPinAttempts: nextFailed));
    await _persist();
    notifyListeners();
    return PinVerifyResult(
      success: false,
      locked: false,
      attemptsRemaining: maxPinAttempts - nextFailed,
      errorCode: 'invalid_pin',
    );
  }

  Future<bool> verifyPin(String pin) async =>
      (await verifyPinDetailed(pin)).success;

  /// Sets a new 6-digit transaction PIN (PBKDF2 hashed in [SecretStorage]).
  /// Returns `false` if [newPin] is not exactly 6 digits.
  Future<bool> setPin(String newPin) async {
    final u = user;
    if (u == null || !RegExp(r'^\d{6}$').hasMatch(newPin)) return false;
    await _secrets.write(
      StateMigration.pinSecretKey(u.id),
      PasswordHasher.hash(newPin),
    );
    _replaceActiveUser(
      u.copyWith(
        requiresPinReset: false,
        failedPinAttempts: 0,
        clearPinLock: true,
      ),
    );
    await _persist();
    notifyListeners();
    return true;
  }

  // ---- Optional Biometrics (behind BiometricAuthService) ----

  Future<bool> toggleBiometrics(
    bool enabled, {
    required String reason,
  }) async {
    if (!enabled) {
      biometricsEnabled = false;
      await _persist();
      notifyListeners();
      return true;
    }
    final available = await _biometrics.isAvailable();
    if (!available) return false;
    final ok = await _biometrics.authenticate(reason: reason);
    if (!ok) return false;
    biometricsEnabled = true;
    await _persist();
    notifyListeners();
    return true;
  }

  Future<bool> authenticateWithBiometrics({required String reason}) async {
    if (!isAuthenticated || !biometricsEnabled || isPinLocked) return false;
    final available = await _biometrics.isAvailable();
    if (!available) return false;
    final ok = await _biometrics.authenticate(reason: reason);
    if (ok) recordUserActivity();
    return ok;
  }

  // ---- KYC Verification (per-user isolated, behind KycService) ----

  KycStatus get kycStatus => user?.kycStatus ?? KycStatus.notSubmitted;

  KycSubmission? get kycSubmission => _activeVault?.kycSubmission;

  /// Submits ID document photo(s) and selfie for the active user, setting status to pending.
  Future<KycSubmission?> submitKyc({
    required KycDocumentType documentType,
    required String idFrontPath,
    String? idBackPath,
    required String selfiePath,
    String? documentRef,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) return null;

    final submission = await _kycService.submit(
      userId: u.id,
      documentType: documentType,
      idFrontPath: idFrontPath,
      idBackPath: idBackPath,
      selfiePath: selfiePath,
      documentRef: documentRef,
    );

    vault.kycSubmission = submission;
    _replaceActiveUser(u.copyWith(kycStatus: KycStatus.pending));
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'KYC submitted',
        body: 'Your identity documents are pending review (Demo).',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return submission;
  }

  /// Demo reviewer action: approves or rejects the active user's pending KYC submission.
  Future<KycSubmission?> reviewKycDemo({
    required bool approve,
    String? rejectionReason,
  }) async {
    final u = user;
    final vault = _activeVault;
    final current = vault?.kycSubmission;
    if (u == null || vault == null || current == null) return null;
    if (current.userId != u.id) {
      throw StateError('Unauthorized: KYC submission belongs to another user.');
    }

    final reviewed = await _kycService.reviewDemo(
      submission: current,
      approve: approve,
      rejectionReason: rejectionReason,
    );
    vault.kycSubmission = reviewed;
    _replaceActiveUser(u.copyWith(kycStatus: reviewed.status));
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: approve ? 'Identity verified' : 'Verification rejected',
        body: approve
            ? 'Your KYC verification has been approved (Demo).'
            : (reviewed.rejectionReason ??
                'Your KYC documents were rejected. Please resubmit.'),
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return reviewed;
  }

  /// Resets a rejected KYC state so the user can submit fresh documents.
  Future<void> resetKycForResubmission() async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) return;
    if (u.kycStatus == KycStatus.verified) return;
    vault.kycSubmission = null;
    _replaceActiveUser(u.copyWith(kycStatus: KycStatus.notSubmitted));
    await _persist();
    notifyListeners();
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    super.dispose();
  }

  // ---- Currency & Ledger Operations (atomic, centimes, idempotent) ----

  Future<void> selectCurrency(String code) async {
    final vault = _activeVault;
    if (vault == null) return;
    vault.selectedCurrency = code;
    await _persist();
    notifyListeners();
  }

  Future<LedgerResult> topUp({
    required int amountCentimes,
    required String currency,
    required String methodLabel,
    String? idempotencyKey,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return const LedgerResult(success: false, errorCode: 'unauthenticated');
    }
    final res = await _ledger.executeTopUp(
      actorUserId: u.id,
      targetUserId: u.id,
      vault: vault,
      amountCentimes: amountCentimes,
      currency: currency,
      methodLabel: methodLabel,
      idempotencyKey: idempotencyKey ?? _uuid.v4(),
    );
    if (res.success && !res.wasDuplicate) {
      await _persist();
      notifyListeners();
    }
    return res;
  }

  Future<LedgerResult> sendTransfer({
    required String recipientName,
    required String recipientAccount,
    required int amountCentimes,
    required String currency,
    String? note,
    bool isOwnTransfer = false,
    String? idempotencyKey,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return const LedgerResult(success: false, errorCode: 'unauthenticated');
    }
    final res = await _ledger.executeTransfer(
      actorUserId: u.id,
      sourceUserId: u.id,
      sourceVault: vault,
      recipientName: recipientName,
      recipientAccount: recipientAccount,
      amountCentimes: amountCentimes,
      currency: currency,
      idempotencyKey: idempotencyKey ?? _uuid.v4(),
      note: note,
      isOwnTransfer: isOwnTransfer,
    );
    if (res.success && !res.wasDuplicate) {
      await _persist();
      notifyListeners();
    }
    return res;
  }

  /// Resolves a recipient's verified full name from a phone number, account number,
  /// or scanned FinEase QR payload BEFORE confirming a transfer.
  Future<RecipientLookupResult?> lookupRecipient(String query) {
    return _directory.lookup(
      query: query,
      registeredUsers: registeredUsers,
      contacts: contacts,
    );
  }

  /// Credits a simulated incoming P2P transfer (Demo) with notification showing
  /// the sender's name and formatted amount.
  Future<LedgerResult> receiveDemoTransfer({
    required String senderName,
    required int amountCentimes,
    required String currency,
    String? note,
    String? idempotencyKey,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return const LedgerResult(success: false, errorCode: 'unauthenticated');
    }
    final res = await _ledger.executeIncomingTransfer(
      actorUserId: u.id,
      targetUserId: u.id,
      vault: vault,
      senderName: senderName,
      amountCentimes: amountCentimes,
      currency: currency,
      idempotencyKey: idempotencyKey ?? _uuid.v4(),
      note: note,
    );
    if (res.success && !res.wasDuplicate) {
      await _persist();
      notifyListeners();
    }
    return res;
  }

  Future<LedgerResult> exchangeCurrency({
    required String fromCode,
    required String toCode,
    required int fromAmountCentimes,
    String? idempotencyKey,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return const LedgerResult(success: false, errorCode: 'unauthenticated');
    }
    final res = await _ledger.executeExchange(
      actorUserId: u.id,
      targetUserId: u.id,
      vault: vault,
      fromCode: fromCode,
      toCode: toCode,
      fromAmountCentimes: fromAmountCentimes,
      idempotencyKey: idempotencyKey ?? _uuid.v4(),
    );
    if (res.success && !res.wasDuplicate) {
      await _persist();
      notifyListeners();
    }
    return res;
  }

  /// Executes an external mock provider payment with atomic debit and automatic
  /// refund on failure.
  Future<LedgerResult> payExternal({
    required int amountCentimes,
    required String currency,
    required String title,
    required String subtitle,
    required TxCategory category,
    required ExternalProviderCall providerCall,
    String? note,
    String? idempotencyKey,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return const LedgerResult(success: false, errorCode: 'unauthenticated');
    }
    final res = await _ledger.executeExternalPayment(
      actorUserId: u.id,
      targetUserId: u.id,
      vault: vault,
      amountCentimes: amountCentimes,
      currency: currency,
      title: title,
      subtitle: subtitle,
      category: category,
      idempotencyKey: idempotencyKey ?? _uuid.v4(),
      providerCall: providerCall,
      note: note,
    );
    if (!res.wasDuplicate) {
      await _persist();
      notifyListeners();
    }
    return res;
  }

  // ---- Bills (Algérie Télécom ADSL/Fibre) & Algérie Poste CCP RIP ----

  Future<TelecomSubscriberInfo?> fetchTelecomBill({
    required TelecomServiceType serviceType,
    required String lineNumber,
  }) =>
      _billsService.fetchTelecomBill(
        serviceType: serviceType,
        lineNumber: lineNumber,
      );

  Future<LedgerResult> payTelecomBill({
    required TelecomSubscriberInfo bill,
    String? paymentSourceLabel,
    String? idempotencyKey,
    bool simulateProviderFailure = false,
  }) {
    final key = idempotencyKey ?? _uuid.v4();
    final kindLabel =
        bill.serviceType == TelecomServiceType.fibre ? 'Fibre' : 'ADSL';
    final sourceSuffix =
        paymentSourceLabel?.trim().isNotEmpty == true
            ? ' • Via ${paymentSourceLabel!.trim()}'
            : '';
    return payExternal(
      amountCentimes: bill.amountCentimes,
      currency: 'DZD',
      title: 'Algérie Télécom $kindLabel',
      subtitle: '${bill.subscriberName} • ${bill.lineNumber} (Demo)',
      category: TxCategory.bills,
      note: '${bill.planName} • Ref ${bill.reference}$sourceSuffix',
      idempotencyKey: key,
      providerCall: () async {
        if (simulateProviderFailure) return false;
        return _billsService.payTelecomBill(bill: bill, idempotencyKey: key);
      },
    );
  }

  Future<CcpAccountInfo?> lookupCcpRip(String rawRip) =>
      _billsService.lookupCcpRip(rawRip);

  Future<LedgerResult> sendCcpTransfer({
    required CcpAccountInfo recipient,
    required int amountCentimes,
    String? note,
    String? paymentSourceLabel,
    String? idempotencyKey,
    bool simulateProviderFailure = false,
  }) {
    final key = idempotencyKey ?? _uuid.v4();
    final baseNote =
        note?.trim().isNotEmpty == true ? note!.trim() : 'CCP RIP transfer (Demo)';
    final fullNote = paymentSourceLabel?.trim().isNotEmpty == true
        ? '$baseNote • Via ${paymentSourceLabel!.trim()}'
        : baseNote;
    return payExternal(
      amountCentimes: amountCentimes,
      currency: 'DZD',
      title: 'CCP • ${recipient.holderName}',
      subtitle: 'RIP ••••${recipient.rip20.substring(16)} (Demo)',
      category: TxCategory.transfers,
      note: fullNote,
      idempotencyKey: key,
      providerCall: () async {
        if (simulateProviderFailure) return false;
        return _billsService.sendCcpTransfer(
          recipient: recipient,
          amountCentimes: amountCentimes,
          idempotencyKey: key,
        );
      },
    );
  }

  // ---- Mobile Phone Top-Up (Mobilis 06 / Djezzy 07 / Ooredoo 05) ----

  Future<LedgerResult> executePhoneTopUp({
    required String rawPhone,
    required int amountCentimes,
    String? paymentSourceLabel,
    String? idempotencyKey,
    bool simulateProviderFailure = false,
  }) async {
    final localPhone = PhoneTopUpService.normalizeLocalMobile(rawPhone);
    final operator = PhoneTopUpService.detectOperator(localPhone);
    if (!PhoneTopUpService.isValidMobile(localPhone) || operator == null) {
      return const LedgerResult(success: false, errorCode: 'invalid_phone');
    }
    final key = idempotencyKey ?? _uuid.v4();
    final sourceSuffix =
        paymentSourceLabel?.trim().isNotEmpty == true
            ? ' • Via ${paymentSourceLabel!.trim()}'
            : '';
    return payExternal(
      amountCentimes: amountCentimes,
      currency: 'DZD',
      title: '${operator.displayName} Top-Up',
      subtitle: '$localPhone (Demo)',
      category: TxCategory.bills,
      note: 'Mobile recharge • ${operator.displayName} (Demo)$sourceSuffix',
      idempotencyKey: key,
      providerCall: () async {
        if (simulateProviderFailure) return false;
        return _phoneTopUpService.topUp(
          operator: operator,
          localPhone10: localPhone,
          amountCentimes: amountCentimes,
          idempotencyKey: key,
        );
      },
    );
  }

  // ---- Deposits: Algerian Banks (RIB), BaridiMob (RIP), & Linked Card (OTP) ----

  List<DepositRequest> get depositRequests =>
      List.unmodifiable(_activeVault?.depositRequests ?? const []);

  String generateDepositReference() => _depositService.generateReference();

  Future<DepositRequest?> submitManualDeposit({
    required DepositMethod method,
    required String providerName,
    required String destinationAccount20,
    required String reference,
    required int amountCentimes,
    required String currency,
    required String receiptPath,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) return null;

    final req = await _depositService.createPendingDeposit(
      userId: u.id,
      method: method,
      providerName: providerName,
      destinationAccount20: destinationAccount20,
      reference: reference,
      amountCentimes: amountCentimes,
      currency: currency,
      receiptPath: receiptPath,
    );
    vault.depositRequests.insert(0, req);
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Deposit pending review',
        body:
            '${Money.format(amountCentimes, Currency.byCode(currency))} via $providerName (Ref $reference) awaiting demo approval.',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return req;
  }

  /// Mock admin reviewer: approves (atomically crediting balance once) or rejects
  /// a pending Algerian bank / BaridiMob deposit request.
  Future<LedgerResult> reviewDepositDemo({
    required String depositId,
    required bool approve,
    String? rejectionReason,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return const LedgerResult(success: false, errorCode: 'unauthenticated');
    }
    final idx = vault.depositRequests.indexWhere((d) => d.id == depositId);
    if (idx < 0) {
      return const LedgerResult(success: false, errorCode: 'not_found');
    }
    final current = vault.depositRequests[idx];
    if (current.userId != u.id) {
      throw StateError('Unauthorized: deposit belongs to another user.');
    }
    if (current.status != DepositStatus.pending) {
      return LedgerResult(
        success: current.status == DepositStatus.approved,
        wasDuplicate: true,
      );
    }

    if (!approve) {
      vault.depositRequests[idx] = current.copyWith(
        status: DepositStatus.rejected,
        reviewedAt: _now(),
        rejectionReason: rejectionReason ?? 'Transfer receipt could not be verified (Demo).',
      );
      vault.notifications.insert(
        0,
        AppNotification(
          id: _uuid.v4(),
          title: 'Deposit rejected (Demo)',
          body:
              '${current.providerName} deposit (${current.reference}) was rejected.',
          date: _now(),
        ),
      );
      await _persist();
      notifyListeners();
      return const LedgerResult(success: false, errorCode: 'deposit_rejected');
    }

    // Atomic credit using deposit ID as idempotency key (never double-credits)
    final creditRes = await topUp(
      amountCentimes: current.amountCentimes,
      currency: current.currency,
      methodLabel: '${current.providerName} (Demo • ${current.reference})',
      idempotencyKey: 'dep_credit_${current.id}',
    );
    if (creditRes.success) {
      vault.depositRequests[idx] = current.copyWith(
        status: DepositStatus.approved,
        reviewedAt: _now(),
      );
      await _persist();
      notifyListeners();
    }
    return creditRes;
  }

  /// Requests a mock 3DS/OTP code for an Edahabia / CIB card deposit.
  Future<OtpChallenge?> requestCardDepositOtp() async {
    final u = user;
    if (u == null) return null;
    final phone = u.phone.isNotEmpty ? u.phone : '+213555234567';
    return _otpService.sendOtp(phone);
  }

  /// Verifies the mock OTP and credits the wallet atomically from a linked card.
  Future<LedgerResult> confirmCardOtpDeposit({
    required String cardLabel,
    required int amountCentimes,
    required String currency,
    required String challengeId,
    required String otpCode,
    String? idempotencyKey,
  }) async {
    final verify = await _otpService.verifyOtp(
      challengeId: challengeId,
      code: otpCode,
    );
    if (!verify.success) {
      return LedgerResult(
        success: false,
        errorCode: verify.errorCode ?? 'otp_invalid',
      );
    }
    return topUp(
      amountCentimes: amountCentimes,
      currency: currency,
      methodLabel: '$cardLabel (Demo OTP)',
      idempotencyKey: idempotencyKey,
    );
  }

  // ---- Cards (tokenized only, never full PAN/CVV) ----

  /// Usable cards (active or ordered; excludes frozen and lost cards).
  List<PaymentCard> get usablePaymentCards =>
      cards.where((c) => c.isUsable).toList(growable: false);

  /// Linked external cards (Edahabia, CIB, Visa).
  List<PaymentCard> get linkedCards =>
      cards.where((c) => c.isLinked).toList(growable: false);

  /// Default payment card (prefers explicit `isDefault` usable card, falls back to first usable).
  PaymentCard? get defaultPaymentCard {
    final usable = usablePaymentCards;
    if (usable.isEmpty) return null;
    for (final c in usable) {
      if (c.isDefault) return c;
    }
    return usable.first;
  }

  /// Marks [cardId] as the user's default payment card.
  Future<bool> setDefaultCard(String cardId) async {
    final vault = _activeVault;
    if (vault == null) return false;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0 || !vault.cards[idx].isUsable) return false;
    for (var i = 0; i < vault.cards.length; i++) {
      vault.cards[i] = vault.cards[i].copyWith(isDefault: i == idx);
    }
    await _persist();
    notifyListeners();
    return true;
  }

  /// Renames a saved card by setting or clearing its nickname.
  Future<bool> renameCard(String cardId, String nickname) async {
    final vault = _activeVault;
    if (vault == null) return false;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return false;
    final trimmed = nickname.trim();
    vault.cards[idx] = trimmed.isEmpty
        ? vault.cards[idx].copyWith(clearNickname: true)
        : vault.cards[idx].copyWith(nickname: trimmed);
    await _persist();
    notifyListeners();
    return true;
  }

  /// Removes a card only after verifying the user's 6-digit transaction PIN.
  Future<PinVerifyResult> removeCardWithPin(String cardId, String pin) async {
    final verify = await verifyPinDetailed(pin);
    if (!verify.success) return verify;
    await deleteCard(cardId);
    return verify;
  }

  Future<void> toggleFreezeCard(String cardId) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return;
    final current = vault.cards[idx];
    if (current.isLost) return; // Lost cards are permanently blocked
    vault.cards[idx] = current.copyWith(
      status: current.isFrozen ? CardStatus.active : CardStatus.frozen,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> updateCardLimit(String cardId, int newLimitCentimes) async {
    final vault = _activeVault;
    if (vault == null || newLimitCentimes <= 0) return;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0 || vault.cards[idx].isLost) return;
    vault.cards[idx] =
        vault.cards[idx].copyWith(monthlyLimitCentimes: newLimitCentimes);
    await _persist();
    notifyListeners();
  }

  Future<void> updateCardSettings(
    String cardId, {
    bool? onlinePayments,
    bool? contactless,
    bool? atmWithdrawals,
  }) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0 || vault.cards[idx].isLost) return;
    vault.cards[idx] = vault.cards[idx].copyWith(
      onlinePayments: onlinePayments,
      contactless: contactless,
      atmWithdrawals: atmWithdrawals,
    );
    await _persist();
    notifyListeners();
  }

  Future<PaymentCard?> orderPhysicalCard({
    required String deliveryAddress,
  }) async {
    final vault = _activeVault;
    if (vault == null) return null;
    final rng = Random.secure();
    final last4 = List.generate(4, (_) => rng.nextInt(10)).join();
    final card = PaymentCard(
      id: _uuid.v4(),
      kind: CardKind.physical,
      network: CardNetwork.finease,
      holder: user?.fullName ?? 'John Doe',
      token: 'tok_fin_${_uuid.v4()}',
      last4: last4,
      expiry: '06/29',
      status: CardStatus.active,
      monthlyLimitCentimes: 1000000, // 10,000.00
      deliveryAddress: deliveryAddress,
      orderStatus: CardOrderStatus.ordered,
      orderedAt: _now(),
    );
    vault.cards.add(card);
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Physical card ordered',
        body: 'Your physical Finease card is on the way to $deliveryAddress.',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return card;
  }

  /// Demo delivery tracker: advances a physical card order one step forward
  /// (`ordered -> producing -> shipped -> delivered`).
  Future<CardOrderStatus?> advancePhysicalCardOrderStatus(String cardId) async {
    final vault = _activeVault;
    if (vault == null) return null;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return null;
    final current = vault.cards[idx];
    if (current.kind != CardKind.physical || current.isLost) return null;
    final next = switch (current.orderStatus) {
      CardOrderStatus.none => CardOrderStatus.ordered,
      CardOrderStatus.ordered => CardOrderStatus.producing,
      CardOrderStatus.producing => CardOrderStatus.shipped,
      CardOrderStatus.shipped => CardOrderStatus.delivered,
      CardOrderStatus.delivered => CardOrderStatus.delivered,
    };
    if (next == current.orderStatus) return next;
    vault.cards[idx] = current.copyWith(orderStatus: next);
    final statusLabel = switch (next) {
      CardOrderStatus.ordered => 'Ordered',
      CardOrderStatus.producing => 'In production',
      CardOrderStatus.shipped => 'Shipped',
      CardOrderStatus.delivered => 'Delivered',
      CardOrderStatus.none => 'Ordered',
    };
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Physical card status updated',
        body: 'Card •••• ${current.safeLast4}: $statusLabel (Demo).',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return next;
  }

  /// Permanently marks a card as lost/stolen and disables all payment channels.
  Future<bool> reportCardLost(String cardId) async {
    final vault = _activeVault;
    if (vault == null) return false;
    final idx = vault.cards.indexWhere((c) => c.id == cardId);
    if (idx < 0) return false;
    final current = vault.cards[idx];
    if (current.isLost) return true;
    vault.cards[idx] = current.copyWith(
      status: CardStatus.lost,
      onlinePayments: false,
      contactless: false,
      atmWithdrawals: false,
      isDefault: false,
    );
    // If this was the default card, promote the first remaining usable card
    if (current.isDefault) {
      final replacementIdx = vault.cards.indexWhere((c) => c.isUsable);
      if (replacementIdx >= 0) {
        vault.cards[replacementIdx] =
            vault.cards[replacementIdx].copyWith(isDefault: true);
      }
    }
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Card reported lost',
        body:
            '${current.displayName} (•••• ${current.safeLast4}) has been permanently blocked.',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return true;
  }

  /// Requests a mock OTP challenge before linking an Edahabia, CIB, or Visa card.
  Future<OtpChallenge?> requestCardLinkOtp() async {
    final u = user;
    if (u == null) return null;
    final phone = u.phone.isNotEmpty ? u.phone : '+213555234567';
    return _otpService.sendOtp(phone);
  }

  /// Verifies OTP, tokenizes an external card (discarding PAN & CVV), and saves
  /// ONLY the opaque token, last 4 digits, expiry, network, bank, and nickname.
  Future<({bool success, PaymentCard? card, String? errorCode})>
      linkExternalCard({
    required CardNetwork network,
    required String bankName,
    required String rawNumberOrLast4,
    required String expiry,
    String? cvv,
    String? nickname,
    required String challengeId,
    required String otpCode,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return (success: false, card: null, errorCode: 'unauthenticated');
    }
    final otpResult = await _otpService.verifyOtp(
      challengeId: challengeId,
      code: otpCode,
    );
    if (!otpResult.success) {
      return (
        success: false,
        card: null,
        errorCode: otpResult.errorCode ?? 'otp_invalid',
      );
    }
    final tok = await _cardTokenization.tokenize(
      network: network,
      bankName: bankName,
      rawNumberOrLast4: rawNumberOrLast4,
      expiry: expiry,
      cvv: cvv,
    );
    if (!tok.success || tok.token == null || tok.last4 == null) {
      return (
        success: false,
        card: null,
        errorCode: tok.errorCode ?? 'tokenization_failed',
      );
    }
    final hasAnyDefault = vault.cards.any((c) => c.isDefault && c.isUsable);
    final card = PaymentCard(
      id: _uuid.v4(),
      kind: CardKind.linked,
      network: network,
      holder: u.fullName,
      token: tok.token!,
      last4: tok.last4!,
      expiry: tok.expiry!,
      status: CardStatus.active,
      monthlyLimitCentimes: 2000000, // 20,000.00
      bankName: bankName.trim(),
      nickname: nickname?.trim().isNotEmpty == true ? nickname!.trim() : null,
      isDefault: !hasAnyDefault,
    );
    vault.cards.add(card);
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Card linked (Demo)',
        body:
            '${card.networkLabel} • ${card.bankName ?? ''} (•••• ${card.safeLast4}) added to your wallet.',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return (success: true, card: card, errorCode: null);
  }

  Future<PaymentCard?> createVirtualCard() async {
    final vault = _activeVault;
    if (vault == null) return null;
    final rng = Random.secure();
    final last4 = List.generate(4, (_) => rng.nextInt(10)).join();
    final card = PaymentCard(
      id: _uuid.v4(),
      kind: CardKind.virtual,
      network: CardNetwork.finease,
      holder: user?.fullName ?? 'John Doe',
      token: 'tok_fin_${_uuid.v4()}',
      last4: last4,
      expiry: '09/29',
      status: CardStatus.active,
      monthlyLimitCentimes: 300000, // 3,000.00
    );
    vault.cards.add(card);
    await _persist();
    notifyListeners();
    return card;
  }

  Future<void> deleteCard(String cardId) async {
    final vault = _activeVault;
    if (vault == null) return;
    final removedWasDefault =
        vault.cards.any((c) => c.id == cardId && c.isDefault);
    vault.cards.removeWhere((c) => c.id == cardId);
    if (removedWasDefault) {
      final replacementIdx = vault.cards.indexWhere((c) => c.isUsable);
      if (replacementIdx >= 0) {
        vault.cards[replacementIdx] =
            vault.cards[replacementIdx].copyWith(isDefault: true);
      }
    }
    await _persist();
    notifyListeners();
  }

  // ---- Online Subscriptions (Feature B: auto-renew, 3-day reminder, retry once) ----

  List<UserSubscription> get subscriptions =>
      List.unmodifiable(_activeVault?.subscriptions ?? const []);

  static DateTime _nextCycleDate(DateTime from, SubscriptionCycle cycle) =>
      cycle == SubscriptionCycle.yearly
          ? DateTime(from.year + 1, from.month, from.day)
          : from.add(const Duration(days: 30));

  Future<({LedgerResult ledger, UserSubscription? subscription})>
      subscribeToPlan({
    required String serviceId,
    required String serviceName,
    required String category,
    required String planName,
    required int amountCentimes,
    required SubscriptionCycle cycle,
    String? paymentCardId,
    required String paymentSourceLabel,
    String? idempotencyKey,
    DateTime? firstNextBillingDate,
  }) async {
    final u = user;
    final vault = _activeVault;
    if (u == null || vault == null) {
      return (
        ledger: const LedgerResult(success: false, errorCode: 'unauthenticated'),
        subscription: null,
      );
    }
    final key = idempotencyKey ?? _uuid.v4();
    final subId = _uuid.v4();
    final res = await payExternal(
      amountCentimes: amountCentimes,
      currency: 'DZD',
      title: serviceName,
      subtitle: '$planName • $paymentSourceLabel',
      category: TxCategory.bills,
      note: 'Subscription • $planName ($paymentSourceLabel)',
      idempotencyKey: key,
      providerCall: () => _subscriptionService.chargeSubscription(
        subscriptionId: subId,
        serviceName: serviceName,
        amountCentimes: amountCentimes,
        currency: 'DZD',
        idempotencyKey: key,
      ),
    );
    if (!res.success || res.wasDuplicate) {
      return (ledger: res, subscription: null);
    }
    final now = _now();
    final sub = UserSubscription(
      id: subId,
      userId: u.id,
      serviceId: serviceId,
      serviceName: serviceName,
      category: category,
      planName: planName,
      amountCentimes: amountCentimes,
      currency: 'DZD',
      cycle: cycle,
      paymentCardId: paymentCardId,
      paymentSourceLabel: paymentSourceLabel,
      status: SubscriptionStatus.active,
      autoRenew: true,
      nextBillingDate: firstNextBillingDate ?? _nextCycleDate(now, cycle),
      history: [
        SubscriptionPaymentRecord(
          id: _uuid.v4(),
          date: now,
          amountCentimes: amountCentimes,
          currency: 'DZD',
          status: 'paid',
          sourceLabel: paymentSourceLabel,
          idempotencyKey: key,
        ),
      ],
    );
    vault.subscriptions.insert(0, sub);
    await _persist();
    notifyListeners();
    return (ledger: res, subscription: sub);
  }

  /// Checks active auto-renewing subscriptions due within 3 days and posts a
  /// single reminder notification per billing cycle.
  Future<int> checkSubscriptionReminders() async {
    final vault = _activeVault;
    if (vault == null) return 0;
    final now = _now();
    var sent = 0;
    for (var i = 0; i < vault.subscriptions.length; i++) {
      final s = vault.subscriptions[i];
      if (s.isDueWithinDays(now, 3) &&
          s.lastRemindedCycleKey != s.currentCycleKey) {
        final daysLeft = s.nextBillingDate.difference(now).inDays.clamp(0, 3);
        vault.notifications.insert(
          0,
          AppNotification(
            id: _uuid.v4(),
            title: 'Upcoming renewal: ${s.serviceName}',
            body:
                '${Money.format(s.amountCentimes, Currency.byCode(s.currency))} renews in $daysLeft day(s) via ${s.paymentSourceLabel}.',
            date: now,
          ),
        );
        vault.subscriptions[i] = s.copyWith(
          lastRemindedCycleKey: s.currentCycleKey,
        );
        sent++;
      }
    }
    if (sent > 0) {
      await _persist();
      notifyListeners();
    }
    return sent;
  }

  Future<void> pauseSubscription(String subId) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.subscriptions.indexWhere((s) => s.id == subId);
    if (idx < 0) return;
    final current = vault.subscriptions[idx];
    if (current.status == SubscriptionStatus.cancelled) return;
    vault.subscriptions[idx] = current.copyWith(
      status: SubscriptionStatus.paused,
      autoRenew: false,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> resumeSubscription(String subId) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.subscriptions.indexWhere((s) => s.id == subId);
    if (idx < 0) return;
    final current = vault.subscriptions[idx];
    if (current.status == SubscriptionStatus.cancelled) return;
    vault.subscriptions[idx] = current.copyWith(
      status: SubscriptionStatus.active,
      autoRenew: true,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> cancelSubscription(String subId) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.subscriptions.indexWhere((s) => s.id == subId);
    if (idx < 0) return;
    final current = vault.subscriptions[idx];
    vault.subscriptions[idx] = current.copyWith(
      status: SubscriptionStatus.cancelled,
      autoRenew: false,
    );
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Subscription cancelled',
        body: '${current.serviceName} auto-renewal has been stopped.',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> changeSubscriptionPaymentSource(
    String subId, {
    String? paymentCardId,
    required String paymentSourceLabel,
  }) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.subscriptions.indexWhere((s) => s.id == subId);
    if (idx < 0) return;
    final current = vault.subscriptions[idx];
    vault.subscriptions[idx] = current.copyWith(
      paymentCardId: paymentCardId,
      clearPaymentCardId: paymentCardId == null,
      paymentSourceLabel: paymentSourceLabel,
      status: current.status == SubscriptionStatus.paymentFailed
          ? SubscriptionStatus.active
          : current.status,
    );
    await _persist();
    notifyListeners();
  }

  /// Processes auto-renewal for a subscription's current billing cycle.
  ///
  /// Guarantees:
  /// - Uses a deterministic cycle key (`sub_renew_<id>_<cycleDate>`) so it
  ///   NEVER double-charges for the same billing cycle.
  /// - On failed renewal: notifies the user and retries ONCE automatically.
  ///   If retry fails, marks `paymentFailed` with zero dangling debit.
  Future<({bool charged, bool retried, bool wasDuplicate, LedgerResult? ledger})>
      processSubscriptionRenewal(
    String subId, {
    bool simulateFirstFailure = false,
    bool simulateRetryFailure = false,
  }) async {
    final vault = _activeVault;
    if (vault == null) {
      return (charged: false, retried: false, wasDuplicate: false, ledger: null);
    }
    final idx = vault.subscriptions.indexWhere((s) => s.id == subId);
    if (idx < 0) {
      return (charged: false, retried: false, wasDuplicate: false, ledger: null);
    }
    final sub = vault.subscriptions[idx];
    if (sub.status == SubscriptionStatus.cancelled ||
        sub.status == SubscriptionStatus.paused) {
      return (charged: false, retried: false, wasDuplicate: false, ledger: null);
    }

    final cycleIdemKey = 'sub_renew_${sub.id}_${sub.currentCycleKey}';
    final alreadyPaid = sub.history.any(
      (h) =>
          h.idempotencyKey == cycleIdemKey &&
          (h.status == 'paid' || h.status == 'retried_paid'),
    );
    if (alreadyPaid) {
      return (charged: false, retried: false, wasDuplicate: true, ledger: null);
    }

    // Attempt 1
    final attempt1 = await payExternal(
      amountCentimes: sub.amountCentimes,
      currency: sub.currency,
      title: '${sub.serviceName} (Renewal)',
      subtitle: '${sub.planName} • ${sub.paymentSourceLabel}',
      category: TxCategory.bills,
      note: 'Auto-renewal • cycle ${sub.currentCycleKey}',
      idempotencyKey: '${cycleIdemKey}_try1',
      providerCall: () async {
        if (simulateFirstFailure) return false;
        return _subscriptionService.chargeSubscription(
          subscriptionId: sub.id,
          serviceName: sub.serviceName,
          amountCentimes: sub.amountCentimes,
          currency: sub.currency,
          idempotencyKey: '${cycleIdemKey}_try1',
        );
      },
    );

    final now = _now();
    if (attempt1.success) {
      final updatedHistory = [
        SubscriptionPaymentRecord(
          id: _uuid.v4(),
          date: now,
          amountCentimes: sub.amountCentimes,
          currency: sub.currency,
          status: 'paid',
          sourceLabel: sub.paymentSourceLabel,
          idempotencyKey: cycleIdemKey,
        ),
        ...sub.history,
      ];
      vault.subscriptions[idx] = sub.copyWith(
        status: SubscriptionStatus.active,
        nextBillingDate: _nextCycleDate(sub.nextBillingDate, sub.cycle),
        history: updatedHistory,
      );
      await _persist();
      notifyListeners();
      return (
        charged: true,
        retried: false,
        wasDuplicate: false,
        ledger: attempt1,
      );
    }

    // Attempt 1 failed -> notify user and retry ONCE automatically
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Renewal failed — retrying once',
        body:
            '${sub.serviceName} renewal failed (${attempt1.errorCode ?? 'provider_failed'}). Retrying once automatically.',
        date: now,
      ),
    );

    final attempt2 = await payExternal(
      amountCentimes: sub.amountCentimes,
      currency: sub.currency,
      title: '${sub.serviceName} (Retry renewal)',
      subtitle: '${sub.planName} • ${sub.paymentSourceLabel}',
      category: TxCategory.bills,
      note: 'Auto-renewal retry • cycle ${sub.currentCycleKey}',
      idempotencyKey: '${cycleIdemKey}_try2',
      providerCall: () async {
        if (simulateRetryFailure) return false;
        return _subscriptionService.chargeSubscription(
          subscriptionId: sub.id,
          serviceName: sub.serviceName,
          amountCentimes: sub.amountCentimes,
          currency: sub.currency,
          idempotencyKey: '${cycleIdemKey}_try2',
        );
      },
    );

    if (attempt2.success) {
      final updatedHistory = [
        SubscriptionPaymentRecord(
          id: _uuid.v4(),
          date: _now(),
          amountCentimes: sub.amountCentimes,
          currency: sub.currency,
          status: 'retried_paid',
          sourceLabel: sub.paymentSourceLabel,
          idempotencyKey: cycleIdemKey,
        ),
        ...sub.history,
      ];
      vault.subscriptions[idx] = sub.copyWith(
        status: SubscriptionStatus.active,
        nextBillingDate: _nextCycleDate(sub.nextBillingDate, sub.cycle),
        history: updatedHistory,
      );
      vault.notifications.insert(
        0,
        AppNotification(
          id: _uuid.v4(),
          title: 'Subscription renewed on retry',
          body: '${sub.serviceName} succeeded on automatic retry.',
          date: _now(),
        ),
      );
      await _persist();
      notifyListeners();
      return (
        charged: true,
        retried: true,
        wasDuplicate: false,
        ledger: attempt2,
      );
    }

    // Both attempts failed -> mark paymentFailed & notify, zero net debit
    final updatedHistory = [
      SubscriptionPaymentRecord(
        id: _uuid.v4(),
        date: _now(),
        amountCentimes: sub.amountCentimes,
        currency: sub.currency,
        status: 'failed',
        sourceLabel: sub.paymentSourceLabel,
        idempotencyKey: cycleIdemKey,
      ),
      ...sub.history,
    ];
    vault.subscriptions[idx] = sub.copyWith(
      status: SubscriptionStatus.paymentFailed,
      history: updatedHistory,
    );
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Subscription payment failed',
        body:
            '${sub.serviceName} failed after retry. Please update your payment card or top up DZD.',
        date: _now(),
      ),
    );
    await _persist();
    notifyListeners();
    return (
      charged: false,
      retried: true,
      wasDuplicate: false,
      ledger: attempt2,
    );
  }

  // ---- Scan to Pay (Feature C: Merchant QR static & dynamic) ----

  Future<LedgerResult> payMerchantQr({
    required FineaseQrPayload merchantPayload,
    required int amountCentimes,
    String? paymentSourceLabel,
    String? idempotencyKey,
    bool simulateProviderFailure = false,
  }) async {
    if (merchantPayload.kind != 'merchant' || amountCentimes <= 0) {
      return const LedgerResult(success: false, errorCode: 'invalid_merchant_qr');
    }
    final key = idempotencyKey ?? _uuid.v4();
    final qrMode = merchantPayload.isDynamic ? 'Dynamic QR' : 'Static QR';
    final sourceSuffix =
        paymentSourceLabel?.trim().isNotEmpty == true
            ? ' • Via ${paymentSourceLabel!.trim()}'
            : '';
    return payExternal(
      amountCentimes: amountCentimes,
      currency: merchantPayload.currency ?? 'DZD',
      title: merchantPayload.displayName,
      subtitle: '$qrMode • ${merchantPayload.identifier} (Demo)',
      category: TxCategory.shopping,
      note: 'Merchant QR payment ($qrMode)$sourceSuffix',
      idempotencyKey: key,
      providerCall: () async => !simulateProviderFailure,
    );
  }

  // ---- Tap to Pay (Feature D: Simulated Contactless behind ContactlessService) ----

  bool tapRequiresPin(int amountCentimes) =>
      amountCentimes > tapToPayPinThresholdCentimes;

  Future<void> updateTapToPayLimits({
    int? perTapLimitCentimes,
    int? pinRequiredAboveCentimes,
  }) async {
    if (perTapLimitCentimes != null && perTapLimitCentimes > 0) {
      tapToPayLimitCentimes = perTapLimitCentimes;
    }
    if (pinRequiredAboveCentimes != null && pinRequiredAboveCentimes >= 0) {
      tapToPayPinThresholdCentimes =
          pinRequiredAboveCentimes.clamp(0, tapToPayLimitCentimes);
    }
    await _persist();
    notifyListeners();
  }

  /// Executes a simulated Tap to Pay transaction behind [ContactlessService].
  /// No real NFC card emulation; enforces per-tap limit, card contactless flag,
  /// PIN/biometric threshold, idempotency, and automatic refund on decline.
  Future<({LedgerResult ledger, ContactlessAuthResult auth})>
      executeSimulatedTapToPay({
    required String cardId,
    required String terminalName,
    required int amountCentimes,
    required bool pinOrBiometricVerified,
    String currency = 'DZD',
    String? idempotencyKey,
    bool simulateFailure = false,
  }) async {
    final vault = _activeVault;
    if (vault == null) {
      return (
        ledger: const LedgerResult(success: false, errorCode: 'unauthenticated'),
        auth: const ContactlessAuthResult(
          approved: false,
          declineReason: 'unauthenticated',
        ),
      );
    }
    final card = vault.cards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) {
      return (
        ledger: const LedgerResult(success: false, errorCode: 'card_not_found'),
        auth: const ContactlessAuthResult(
          approved: false,
          declineReason: 'card_not_found',
        ),
      );
    }

    // Pre-check contactless rules before touching wallet balance
    final key = idempotencyKey ?? _uuid.v4();
    if (!card.isUsable ||
        !card.contactless ||
        amountCentimes <= 0 ||
        amountCentimes > tapToPayLimitCentimes ||
        (amountCentimes > tapToPayPinThresholdCentimes &&
            !pinOrBiometricVerified)) {
      final preAuth = await _contactlessService.authorizeTap(
        card: card,
        terminalName: terminalName,
        amountCentimes: amountCentimes,
        currency: currency,
        perTapLimitCentimes: tapToPayLimitCentimes,
        pinRequiredAboveCentimes: tapToPayPinThresholdCentimes,
        pinOrBiometricVerified: pinOrBiometricVerified,
        idempotencyKey: key,
        simulateFailure: simulateFailure,
      );
      return (
        ledger: LedgerResult(
          success: false,
          errorCode: preAuth.declineReason ?? 'declined',
        ),
        auth: preAuth,
      );
    }

    ContactlessAuthResult authResult = const ContactlessAuthResult(
      approved: false,
      declineReason: 'declined',
    );
    final ledgerRes = await payExternal(
      amountCentimes: amountCentimes,
      currency: currency,
      title: terminalName,
      subtitle: 'Tap to Pay • ${card.displayName} •••• ${card.safeLast4} (Demo)',
      category: TxCategory.shopping,
      note: 'Simulated contactless payment (Demo)',
      idempotencyKey: key,
      providerCall: () async {
        authResult = await _contactlessService.authorizeTap(
          card: card,
          terminalName: terminalName,
          amountCentimes: amountCentimes,
          currency: currency,
          perTapLimitCentimes: tapToPayLimitCentimes,
          pinRequiredAboveCentimes: tapToPayPinThresholdCentimes,
          pinOrBiometricVerified: pinOrBiometricVerified,
          idempotencyKey: key,
          simulateFailure: simulateFailure,
        );
        return authResult.approved;
      },
    );
    return (ledger: ledgerRes, auth: authResult);
  }

  // ---- Scheduled deposits & notifications & profile ----

  Future<void> addScheduledDeposit({
    required int amountCentimes,
    required String currency,
    required String frequency,
    required int dayOfMonth,
    required String goalName,
  }) async {
    final vault = _activeVault;
    if (vault == null || amountCentimes <= 0) return;
    vault.scheduledDeposits.add(
      ScheduledDeposit(
        id: _uuid.v4(),
        amountCentimes: amountCentimes,
        currency: currency,
        frequency: frequency,
        dayOfMonth: dayOfMonth,
        goalName: goalName,
      ),
    );
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Auto-savings scheduled',
        body:
            '${Money.format(amountCentimes, Currency.byCode(currency), compactWhole: true)} $frequency for "$goalName".',
        date: DateTime.now(),
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> toggleScheduledDeposit(String id) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.scheduledDeposits.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    vault.scheduledDeposits[idx] = vault.scheduledDeposits[idx]
        .copyWith(active: !vault.scheduledDeposits[idx].active);
    await _persist();
    notifyListeners();
  }

  // ---- Beneficiaries (Contacts), Notifications & Change 6-digit PIN ----

  Future<PinVerifyResult> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!RegExp(r'^\d{6}$').hasMatch(newPin)) {
      return const PinVerifyResult(
        success: false,
        errorCode: 'invalid_new_pin',
      );
    }
    final check = await verifyPinDetailed(currentPin);
    if (!check.success) return check;
    final ok = await setPin(newPin);
    return PinVerifyResult(
      success: ok,
      errorCode: ok ? null : 'pin_update_failed',
    );
  }

  Future<Contact?> addContact({
    required String name,
    required String accountNumber,
    String? bank,
  }) async {
    final vault = _activeVault;
    final trimmedName = name.trim();
    final trimmedAcc = accountNumber.trim();
    if (vault == null || trimmedName.isEmpty || trimmedAcc.isEmpty) return null;
    final contact = Contact(
      id: _uuid.v4(),
      name: trimmedName,
      accountNumber: trimmedAcc,
      bank: bank?.trim().isNotEmpty == true ? bank!.trim() : 'Finease Demo',
    );
    vault.contacts.insert(0, contact);
    await _persist();
    notifyListeners();
    return contact;
  }

  Future<bool> updateContact({
    required String id,
    required String name,
    required String accountNumber,
    String? bank,
  }) async {
    final vault = _activeVault;
    if (vault == null) return false;
    final idx = vault.contacts.indexWhere((c) => c.id == id);
    if (idx < 0) return false;
    final trimmedName = name.trim();
    final trimmedAcc = accountNumber.trim();
    if (trimmedName.isEmpty || trimmedAcc.isEmpty) return false;
    vault.contacts[idx] = Contact(
      id: id,
      name: trimmedName,
      accountNumber: trimmedAcc,
      bank: bank?.trim().isNotEmpty == true ? bank!.trim() : vault.contacts[idx].bank,
    );
    await _persist();
    notifyListeners();
    return true;
  }

  Future<bool> deleteContact(String id) async {
    final vault = _activeVault;
    if (vault == null) return false;
    final before = vault.contacts.length;
    vault.contacts.removeWhere((c) => c.id == id);
    if (vault.contacts.length == before) return false;
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> markNotificationRead(String id) async {
    final vault = _activeVault;
    if (vault == null) return;
    final idx = vault.notifications.indexWhere((n) => n.id == id);
    if (idx < 0 || vault.notifications[idx].read) return;
    vault.notifications[idx] = vault.notifications[idx].copyWith(read: true);
    await _persist();
    notifyListeners();
  }

  Future<void> clearReadNotifications() async {
    final vault = _activeVault;
    if (vault == null) return;
    vault.notifications.removeWhere((n) => n.read);
    await _persist();
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    final vault = _activeVault;
    if (vault == null) return;
    vault.notifications =
        vault.notifications.map((n) => n.copyWith(read: true)).toList();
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
  }) async {
    final u = user;
    if (u == null) return;
    user = u.copyWith(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      country: country,
      address: address,
      city: city,
    );
    final idx = registeredUsers.indexWhere((x) => x.id == u.id);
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

  // ---- Analytics helpers (integer centimes) ----

  int totalSpentCentimes(String currency) => transactions
      .where((t) =>
          t.currency == currency &&
          t.amountCentimes < 0 &&
          t.status != 'refunded')
      .fold(0, (sum, t) => sum + t.amountCentimes.abs());

  int totalIncomeCentimes(String currency) => transactions
      .where((t) =>
          t.currency == currency &&
          t.amountCentimes > 0 &&
          t.type != TxType.refund)
      .fold(0, (sum, t) => sum + t.amountCentimes);

  Map<TxCategory, int> spendingByCategoryCentimes(String currency) {
    final map = <TxCategory, int>{};
    for (final t in transactions) {
      if (t.currency == currency &&
          t.amountCentimes < 0 &&
          t.status != 'refunded') {
        map[t.category] = (map[t.category] ?? 0) + t.amountCentimes.abs();
      }
    }
    return map;
  }
}
