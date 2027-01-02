import 'dart:convert';

import 'package:finease/core/money/money.dart';
import 'package:finease/core/security/password_hasher.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/data/models.dart';
import 'package:finease/data/state_migration.dart';
import 'package:finease/services/secret_storage.dart';
import 'package:finease/services/wallet_ledger_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Money integer centimes arithmetic & formatting', () {
    test('parseToCentimes parses decimals accurately without float drift', () {
      expect(Money.parseToCentimes('0'), 0);
      expect(Money.parseToCentimes('1'), 100);
      expect(Money.parseToCentimes('12.5'), 1250);
      expect(Money.parseToCentimes('12.34'), 1234);
      expect(Money.parseToCentimes('12,50'), 1250);
      expect(Money.parseToCentimes('1,250.50'), 125050);
      expect(Money.parseToCentimes(' 45 000.05 '), 4500005);

      // Rejects invalid / negative / over-precision inputs
      expect(Money.parseToCentimes(''), isNull);
      expect(Money.parseToCentimes('-10.00'), isNull);
      expect(Money.parseToCentimes('10.123'), isNull);
      expect(Money.parseToCentimes('abc'), isNull);

      // Exact integer addition (no 0.1 + 0.2 = 0.30000000000000004 drift)
      final sum = Money.parseToCentimes('0.10')! + Money.parseToCentimes('0.20')!;
      expect(sum, 30);
      expect(Money.format(sum, Currency.byCode('USD')), r'$0.30');
    });

    test('convertCentimes uses exact BigInt micro-rates across currencies', () {
      // $100.00 USD -> EUR (0.85) = €85.00
      expect(
        Money.convertCentimes(
          amountCentimes: 10000,
          fromCode: 'USD',
          toCode: 'EUR',
        ),
        8500,
      );

      // $10.00 USD -> DZD (134.50) = 1,345.00 DZD (134500 centimes)
      expect(
        Money.convertCentimes(
          amountCentimes: 1000,
          fromCode: 'USD',
          toCode: 'DZD',
        ),
        134500,
      );

      // Large amount without 64-bit intermediate overflow
      expect(
        Money.convertCentimes(
          amountCentimes: 1000000000, // 10,000,000.00 USD
          fromCode: 'USD',
          toCode: 'DZD',
        ),
        134500000000,
      );

      // Same currency & non-positive guards
      expect(
        Money.convertCentimes(
          amountCentimes: 12345,
          fromCode: 'DZD',
          toCode: 'DZD',
        ),
        12345,
      );
      expect(
        Money.convertCentimes(
          amountCentimes: 0,
          fromCode: 'USD',
          toCode: 'EUR',
        ),
        0,
      );
      expect(
        Money.convertCentimes(
          amountCentimes: -500,
          fromCode: 'USD',
          toCode: 'EUR',
        ),
        0,
      );
    });

    test('format / formatEditable / formatPlain handle signs and compactWhole', () {
      final usd = Currency.byCode('USD');
      final dzd = Currency.byCode('DZD');

      expect(Money.format(245000, usd), r'$2,450.00');
      expect(Money.format(245000, usd, compactWhole: true), r'$2,450');
      expect(Money.format(-1475, usd, signed: true), r'-$14.75');
      expect(Money.format(1475, usd, signed: true), r'+$14.75');
      expect(Money.format(4500000, dzd), 'د.ج 45,000.00');
      expect(Money.formatEditable(125000, trimZeroCents: true), '1250');
      expect(Money.formatEditable(125050, trimZeroCents: true), '1250.50');
      expect(Money.formatPlain(-125050), '-1,250.50');
    });
  });

  group('PBKDF2 hashing & card tokenization', () {
    test('PasswordHasher hashes with random salts and verifies in constant time', () {
      final h1 = PasswordHasher.hash('Secret123!');
      final h2 = PasswordHasher.hash('Secret123!');

      expect(PasswordHasher.isPbkdf2Hash(h1), isTrue);
      expect(h1, isNot(equals(h2))); // distinct random salt
      expect(PasswordHasher.verify('Secret123!', h1), isTrue);
      expect(PasswordHasher.verify('Secret123!', h2), isTrue);
      expect(PasswordHasher.verify('WrongPass!', h1), isFalse);
      expect(PasswordHasher.verify('Secret123!', 'not_a_hash'), isFalse);
      expect(PasswordHasher.verify('Secret123!', 'pbkdf2_sha256\$0\$aa\$bb'), isFalse);
    });

    test('PaymentCard.sanitizeLast4 never throws on short, empty, or malformed input', () {
      expect(PaymentCard.sanitizeLast4('4532 8910 2234 3971'), '3971');
      expect(PaymentCard.sanitizeLast4('42'), '0042');
      expect(PaymentCard.sanitizeLast4('7'), '0007');
      expect(PaymentCard.sanitizeLast4(''), '0000');
      expect(PaymentCard.sanitizeLast4('****'), '0000');
      expect(PaymentCard.sanitizeLast4(null), '0000');
    });

    test('PaymentCard & UserProfile JSON omit PAN, CVV, passwordHash, and passcode', () {
      const card = PaymentCard(
        id: 'c1',
        kind: CardKind.virtual,
        holder: 'Amina Benali',
        token: 'tok_fin_abc123',
        last4: '3971',
        expiry: '05/28',
        status: CardStatus.active,
        monthlyLimitCentimes: 500000,
      );
      final cardJson = card.toJson();
      expect(cardJson.containsKey('number'), isFalse);
      expect(cardJson.containsKey('cvv'), isFalse);
      expect(cardJson['token'], 'tok_fin_abc123');
      expect(cardJson['last4'], '3971');

      const profile = UserProfile(
        id: 'u1',
        email: 'amina@finease.dz',
        firstName: 'Amina',
        lastName: 'Benali',
        phone: '+213 551 00 00 00',
        country: 'Algeria',
        accountType: 'personal',
        accountNumber: '123456789012',
      );
      final userJson = profile.toJson();
      expect(userJson.containsKey('passwordHash'), isFalse);
      expect(userJson.containsKey('passcode'), isFalse);
    });
  });

  group('v1 -> v2 State Migration', () {
    test('migrates amounts to centimes, strips PAN/CVV/passcode, upgrades password to PBKDF2',
        () async {
      final legacyPasswordB64 = base64Encode(utf8.encode('finease::Secret99!'));
      final v1Payload = {
        'hasSeenOnboarding': true,
        'isAuthenticated': true,
        'localeCode': 'ar',
        'selectedCurrency': 'DZD',
        'user': {
          'email': 'amina@finease.dz',
          'firstName': 'Amina',
          'lastName': 'Benali',
          'phone': '+213 551 11 22 33',
          'country': 'Algeria',
          'accountType': 'personal',
          'accountNumber': '111222333444',
          'passwordHash': legacyPasswordB64,
          'passcode': '5678',
          'identityVerified': true,
        },
        'registeredUsers': [
          {
            'email': 'amina@finease.dz',
            'firstName': 'Amina',
            'lastName': 'Benali',
            'phone': '+213 551 11 22 33',
            'country': 'Algeria',
            'accountType': 'personal',
            'accountNumber': '111222333444',
            'passwordHash': legacyPasswordB64,
            'passcode': '5678',
            'identityVerified': true,
          },
        ],
        'balances': {
          'USD': 2450.75,
          'DZD': 45000.50,
          'EUR': 12.05,
        },
        'transactions': [
          {
            'id': 'tx_legacy_1',
            'type': 'cardPayment',
            'category': 'food',
            'title': 'Cafe Algiers',
            'subtitle': 'Card',
            'amount': -14.75,
            'currency': 'USD',
            'date': '2026-12-01T10:00:00.000Z',
          },
        ],
        'cards': [
          {
            'id': 'card_legacy_1',
            'kind': 'virtual',
            'holder': 'Amina Benali',
            'number': '4532891022343971',
            'expiry': '05/27',
            'cvv': '842',
            'status': 'active',
            'monthlyLimit': 5000.0,
            'spentThisMonth': 1248.50,
          },
        ],
        'scheduledDeposits': [
          {
            'id': 'dep_1',
            'amount': 250.25,
            'currency': 'USD',
            'frequency': 'Monthly',
            'dayOfMonth': 5,
            'goalName': 'Travel',
            'active': true,
          },
        ],
        'contacts': [],
        'notifications': [],
      };

      SharedPreferences.setMockInitialValues({
        StateMigration.v1StorageKey: jsonEncode(v1Payload),
      });

      final secrets = InMemorySecretStorage();
      final store = AppStore(secrets: secrets);
      await store.init();

      // Legacy v1 key must be removed and v2 key written without sensitive fields
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(StateMigration.v1StorageKey), isNull);
      final rawV2 = prefs.getString(StateMigration.v2StorageKey);
      expect(rawV2, isNotNull);
      expect(rawV2, isNot(contains('4532891022343971')));
      expect(rawV2, isNot(contains('"cvv"')));
      expect(rawV2, isNot(contains('"number"')));
      expect(rawV2, isNot(contains('"passcode"')));
      expect(rawV2, isNot(contains('"passwordHash"')));
      expect(rawV2, isNot(contains(legacyPasswordB64)));

      final v2Decoded = jsonDecode(rawV2!) as Map<String, dynamic>;
      final migratedUserMap =
          (v2Decoded['registeredUsers'] as List).single as Map<String, dynamic>;
      expect(migratedUserMap.containsKey('passcode'), isFalse);
      expect(migratedUserMap.containsKey('passwordHash'), isFalse);
      final vaultMap = (v2Decoded['vaultsByUserId']
          as Map<String, dynamic>)[migratedUserMap['id']] as Map<String, dynamic>;
      final migratedCardMap =
          (vaultMap['cards'] as List).single as Map<String, dynamic>;
      expect(migratedCardMap.containsKey('number'), isFalse);
      expect(migratedCardMap.containsKey('cvv'), isFalse);

      // Monetary values converted accurately to centimes
      expect(store.localeCode, 'ar');
      expect(store.selectedCurrency, 'DZD');
      expect(store.balancesCentimes['USD'], 245075);
      expect(store.balancesCentimes['DZD'], 4500050);
      expect(store.balancesCentimes['EUR'], 1205);
      expect(store.transactions.single.amountCentimes, -1475);
      expect(store.scheduledDeposits.single.amountCentimes, 25025);

      // Card tokenized, safe last4 preserved, limits converted
      final card = store.cards.single;
      expect(card.token, startsWith('tok_fin_'));
      expect(card.last4, '3971');
      expect(card.expiry, '05/27');
      expect(card.monthlyLimitCentimes, 500000);
      expect(card.spentThisMonthCentimes, 124850);

      // Plaintext passcode deleted & user forced to set new PIN
      expect(store.requiresPinReset, isTrue);
      expect(await store.verifyPin('5678'), isFalse);

      // Legacy password upgraded to PBKDF2 in SecretStorage and login works
      final storedPwdHash =
          await secrets.read(StateMigration.passwordSecretKey(store.user!.id));
      expect(PasswordHasher.isPbkdf2Hash(storedPwdHash), isTrue);

      await store.logout();
      expect(await store.login('amina@finease.dz', 'WrongPassword'), isNotNull);
      expect(await store.login('amina@finease.dz', 'Secret99!'), isNull);

      // User sets a new 6-digit PIN -> requiresPinReset becomes false & new PIN verifies
      expect(await store.setPin('987654'), isTrue);
      expect(store.requiresPinReset, isFalse);
      expect(await store.verifyPin('987654'), isTrue);
      expect(await store.verifyPin('567890'), isFalse);
    });
  });

  group('Per-user vault isolation', () {
    test('users cannot see each other balances, transactions, cards, contacts, or notifications',
        () async {
      final secrets = InMemorySecretStorage();
      final store = AppStore(secrets: secrets);
      await store.init();

      // User A (Demo John)
      await store.loginAsDemo();
      final johnStartUsd = store.balancesCentimes['USD']!;
      await store.topUp(
        amountCentimes: 77700,
        currency: 'USD',
        methodLabel: 'Demo Card •••• 4242',
      );
      final johnTxCount = store.transactions.length;
      final johnCardCount = store.cards.length;
      final johnContactCount = store.contacts.length;

      // Logout clears active view
      await store.logout();
      expect(store.isAuthenticated, isFalse);
      expect(store.balancesCentimes, isEmpty);
      expect(store.transactions, isEmpty);
      expect(store.cards, isEmpty);
      expect(store.contacts, isEmpty);
      expect(store.notifications, isEmpty);

      // User B registers with 0 starter funds
      store
        ..draftEmail = 'karim@finease.dz'
        ..draftFirstName = 'Karim'
        ..draftLastName = 'Haddad'
        ..draftPhone = '+213 661 22 33 44'
        ..draftPassword = 'KarimPass1!'
        ..draftPasscode = '432109';
      await store.completeRegistration(startWithStarterFunds: false);

      expect(store.user!.identityVerified, isFalse);
      expect(store.balancesCentimes['USD'], 0);
      expect(store.transactions, isEmpty);
      expect(store.cards.length, 1);
      expect(store.cards.single.holder, 'Karim Haddad');
      expect(store.contacts, isEmpty);
      expect(store.notifications.length, 1);

      // Log back in as User A -> User A's exact vault restored
      await store.logout();
      expect(await store.login('john.doe@finease.com', 'Password123!'), isNull);
      expect(store.balancesCentimes['USD'], johnStartUsd + 77700);
      expect(store.transactions.length, johnTxCount);
      expect(store.cards.length, johnCardCount);
      expect(store.contacts.length, johnContactCount);
    });

    test('MockWalletLedgerService rejects cross-user access with StateError', () async {
      final ledger = MockWalletLedgerService();
      final vault = UserVault(balancesCentimes: {'USD': 10000});

      expect(
        () => ledger.executeTopUp(
          actorUserId: 'usr_attacker',
          targetUserId: 'usr_victim',
          vault: vault,
          amountCentimes: 5000,
          currency: 'USD',
          methodLabel: 'Demo',
          idempotencyKey: 'k1',
        ),
        throwsStateError,
      );

      expect(
        () => ledger.executeTransfer(
          actorUserId: 'usr_attacker',
          sourceUserId: 'usr_victim',
          sourceVault: vault,
          recipientName: 'Attacker',
          recipientAccount: '000000000000',
          amountCentimes: 5000,
          currency: 'USD',
          idempotencyKey: 'k2',
        ),
        throwsStateError,
      );

      expect(vault.balancesCentimes['USD'], 10000);
    });
  });

  group('Double-tap idempotency & automatic refund on provider failure', () {
    test('duplicate idempotency keys never double-charge or double-credit', () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      await store.init();
      await store.loginAsDemo();

      final startUsd = store.balancesCentimes['USD']!;
      final startEur = store.balancesCentimes['EUR']!;

      // Top-up double tap
      final t1 = await store.topUp(
        amountCentimes: 10000,
        currency: 'USD',
        methodLabel: 'Demo Card',
        idempotencyKey: 'idem_topup_1',
      );
      final t2 = await store.topUp(
        amountCentimes: 10000,
        currency: 'USD',
        methodLabel: 'Demo Card',
        idempotencyKey: 'idem_topup_1',
      );
      expect(t1.success, isTrue);
      expect(t1.wasDuplicate, isFalse);
      expect(t2.success, isTrue);
      expect(t2.wasDuplicate, isTrue);
      expect(t2.transaction!.id, t1.transaction!.id);
      expect(store.balancesCentimes['USD'], startUsd + 10000);

      // Transfer double tap
      final tr1 = await store.sendTransfer(
        recipientName: 'Kristin Watson',
        recipientAccount: '851593578426',
        amountCentimes: 5000,
        currency: 'USD',
        idempotencyKey: 'idem_tx_1',
      );
      final tr2 = await store.sendTransfer(
        recipientName: 'Kristin Watson',
        recipientAccount: '851593578426',
        amountCentimes: 5000,
        currency: 'USD',
        idempotencyKey: 'idem_tx_1',
      );
      expect(tr1.wasDuplicate, isFalse);
      expect(tr2.wasDuplicate, isTrue);
      expect(store.balancesCentimes['USD'], startUsd + 5000);

      // Exchange double tap
      final ex1 = await store.exchangeCurrency(
        fromCode: 'USD',
        toCode: 'EUR',
        fromAmountCentimes: 10000,
        idempotencyKey: 'idem_ex_1',
      );
      final ex2 = await store.exchangeCurrency(
        fromCode: 'USD',
        toCode: 'EUR',
        fromAmountCentimes: 10000,
        idempotencyKey: 'idem_ex_1',
      );
      expect(ex1.wasDuplicate, isFalse);
      expect(ex2.wasDuplicate, isTrue);
      expect(store.balancesCentimes['USD'], startUsd - 5000);
      expect(store.balancesCentimes['EUR'], startEur + 8500);

      // External payment double tap does not re-invoke provider
      int calls = 0;
      final p1 = await store.payExternal(
        amountCentimes: 2500,
        currency: 'USD',
        title: 'Algérie Télécom Fibre',
        subtitle: 'Demo provider',
        category: TxCategory.bills,
        idempotencyKey: 'idem_bill_1',
        providerCall: () async {
          calls++;
          return true;
        },
      );
      final p2 = await store.payExternal(
        amountCentimes: 2500,
        currency: 'USD',
        title: 'Algérie Télécom Fibre',
        subtitle: 'Demo provider',
        category: TxCategory.bills,
        idempotencyKey: 'idem_bill_1',
        providerCall: () async {
          calls++;
          return true;
        },
      );
      expect(calls, 1);
      expect(p1.success, isTrue);
      expect(p2.wasDuplicate, isTrue);
      expect(store.balancesCentimes['USD'], startUsd - 7500);
    });

    test('failed external provider call (false or exception) automatically refunds', () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;

      // Case 1: provider returns false
      final r1 = await store.payExternal(
        amountCentimes: 200000, // 2,000.00 DZD
        currency: 'DZD',
        title: 'Mobilis Top-Up',
        subtitle: '0661223344',
        category: TxCategory.bills,
        providerCall: () async => false,
      );
      expect(r1.success, isFalse);
      expect(r1.refunded, isTrue);
      expect(r1.errorCode, 'provider_failed_refunded');
      expect(r1.transaction!.status, 'refunded');
      expect(r1.refundTransaction!.type, TxType.refund);
      expect(r1.refundTransaction!.amountCentimes, 200000);
      expect(store.balancesCentimes['DZD'], startDzd);

      // Case 2: provider throws an exception
      final r2 = await store.payExternal(
        amountCentimes: 150000, // 1,500.00 DZD
        currency: 'DZD',
        title: 'Algérie Télécom ADSL',
        subtitle: 'Subscriber 021998877',
        category: TxCategory.bills,
        providerCall: () async => throw Exception('Gateway timeout'),
      );
      expect(r2.success, isFalse);
      expect(r2.refunded, isTrue);
      expect(r2.refundTransaction!.type, TxType.refund);
      expect(r2.refundTransaction!.amountCentimes, 150000);
      expect(store.balancesCentimes['DZD'], startDzd);

      // Verify refund transactions appear in ledger and balance is intact
      final refundTxs =
          store.transactions.where((t) => t.type == TxType.refund).toList();
      expect(refundTxs.length, 2);
    });
  });
}
