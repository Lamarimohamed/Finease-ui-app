import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../core/money/money.dart';
import '../core/security/password_hasher.dart';
import '../services/secret_storage.dart';
import 'models.dart';

/// Migrates persisted local state from `finease_mvp_state_v1` to `v2`.
///
/// Guarantees:
/// 1. Converts all `double` amounts (balances, transactions, card limits/spent,
///    scheduled deposits) to integer centimes.
/// 2. Deletes stored full card numbers (`number`) and `cvv`, keeping only an
///    opaque token, safe `last4`, and `expiry`.
/// 3. Deletes plaintext `passcode` from every user and marks `requiresPinReset: true`.
/// 4. Upgrades legacy base64 password hashes into salted PBKDF2-HMAC-SHA256
///    stored in [SecretStorage], removing password hashes from SharedPreferences.
/// 5. Isolates the migrated vault under the active user's `userId` only.
class StateMigration {
  StateMigration._();

  static const int currentSchemaVersion = 2;
  static const String v1StorageKey = 'finease_mvp_state_v1';
  static const String v2StorageKey = 'finease_mvp_state_v2';
  static const _uuid = Uuid();

  static String passwordSecretKey(String userId) => 'finease_pwd_$userId';
  static String pinSecretKey(String userId) => 'finease_pin_$userId';

  static Future<Map<String, dynamic>> migrateV1ToV2({
    required Map<String, dynamic> v1,
    required SecretStorage secrets,
  }) async {
    final rawUsers = (v1['registeredUsers'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final rawActiveUser = v1['user'] as Map<String, dynamic>?;

    final emailToId = <String, String>{};
    final migratedUsers = <Map<String, dynamic>>[];

    Future<Map<String, dynamic>> migrateOneUser(Map<String, dynamic> u) async {
      final email = (u['email'] as String? ?? 'user@finease.com').trim();
      final emailKey = email.toLowerCase();
      final id = emailToId.putIfAbsent(
        emailKey,
        () => (u['id'] as String?) ?? 'usr_${_uuid.v4()}',
      );

      // Upgrade legacy base64 password hash -> PBKDF2 in SecretStorage
      final legacyHash = u['passwordHash'] as String?;
      if (legacyHash != null && legacyHash.isNotEmpty) {
        String pbkdf2;
        if (PasswordHasher.isPbkdf2Hash(legacyHash)) {
          pbkdf2 = legacyHash;
        } else {
          final decoded = _tryDecodeLegacyBase64Password(legacyHash);
          pbkdf2 = PasswordHasher.hash(decoded ?? legacyHash);
        }
        await secrets.write(passwordSecretKey(id), pbkdf2);
      }

      // Explicitly delete any legacy plaintext passcode and force user to set a new PIN
      await secrets.delete(pinSecretKey(id));

      return UserProfile(
        id: id,
        email: email,
        firstName: (u['firstName'] as String?) ?? '',
        lastName: (u['lastName'] as String?) ?? '',
        phone: (u['phone'] as String?) ?? '',
        country: (u['country'] as String?) ?? '',
        dateOfBirth: u['dateOfBirth'] as String?,
        address: u['address'] as String?,
        city: u['city'] as String?,
        postalCode: u['postalCode'] as String?,
        accountType: (u['accountType'] as String?) ?? 'personal',
        accountNumber: (u['accountNumber'] as String?) ?? '167894264852',
        identityVerified: (u['identityVerified'] as bool?) ?? false,
        requiresPinReset: true,
      ).toJson();
    }

    for (final u in rawUsers) {
      migratedUsers.add(await migrateOneUser(u));
    }

    String? activeUserId;
    if (rawActiveUser != null) {
      final activeEmail =
          (rawActiveUser['email'] as String? ?? '').trim().toLowerCase();
      if (emailToId.containsKey(activeEmail)) {
        activeUserId = emailToId[activeEmail];
      } else {
        final migratedActive = await migrateOneUser(rawActiveUser);
        migratedUsers.add(migratedActive);
        activeUserId = migratedActive['id'] as String;
      }
    } else if (migratedUsers.isNotEmpty) {
      activeUserId = migratedUsers.first['id'] as String;
    }

    // Convert v1 global balances/transactions/cards/scheduledDeposits to centimes & tokenized cards
    final balancesCentimes = <String, int>{
      for (final c in Currency.all) c.code: 0,
    };
    final rawBalances = v1['balances'] as Map<String, dynamic>? ?? {};
    for (final entry in rawBalances.entries) {
      balancesCentimes[entry.key] = Money.fromLegacyMajor(entry.value as num);
    }

    final migratedTxs = <Map<String, dynamic>>[];
    for (final rawTx in (v1['transactions'] as List? ?? [])) {
      final t = rawTx as Map<String, dynamic>;
      final amountCentimes = t.containsKey('amountCentimes')
          ? (t['amountCentimes'] as num).toInt()
          : Money.fromLegacyMajor((t['amount'] as num?) ?? 0);
      migratedTxs.add({
        'id': t['id'] ?? _uuid.v4(),
        'type': t['type'] ?? TxType.cardPayment.name,
        'category': t['category'] ?? TxCategory.other.name,
        'title': t['title'] ?? '',
        'subtitle': t['subtitle'] ?? '',
        'amountCentimes': amountCentimes,
        'currency': t['currency'] ?? 'USD',
        'date': t['date'] ?? DateTime.now().toIso8601String(),
        'note': t['note'],
        'status': t['status'] ?? 'completed',
        'idempotencyKey': t['idempotencyKey'],
      });
    }

    final migratedCards = <Map<String, dynamic>>[];
    for (final rawCard in (v1['cards'] as List? ?? [])) {
      final c = rawCard as Map<String, dynamic>;
      // Strip `number` and `cvv`, keep only opaque token + safe last4 + expiry
      final rawLast4 = (c['last4'] as String?) ?? (c['number'] as String?);
      final safeLast4 = PaymentCard.sanitizeLast4(rawLast4);
      final limitCentimes = c.containsKey('monthlyLimitCentimes')
          ? (c['monthlyLimitCentimes'] as num).toInt()
          : Money.fromLegacyMajor((c['monthlyLimit'] as num?) ?? 5000);
      final spentCentimes = c.containsKey('spentThisMonthCentimes')
          ? (c['spentThisMonthCentimes'] as num).toInt()
          : Money.fromLegacyMajor((c['spentThisMonth'] as num?) ?? 0);

      migratedCards.add({
        'id': c['id'] ?? _uuid.v4(),
        'kind': c['kind'] ?? CardKind.virtual.name,
        'holder': c['holder'] ?? '',
        'token': (c['token'] as String?) ?? 'tok_fin_${_uuid.v4()}',
        'last4': safeLast4,
        'expiry': c['expiry'] ?? '05/27',
        'status': c['status'] ?? CardStatus.active.name,
        'monthlyLimitCentimes': limitCentimes,
        'spentThisMonthCentimes': spentCentimes,
        'onlinePayments': c['onlinePayments'] ?? true,
        'contactless': c['contactless'] ?? true,
        'atmWithdrawals': c['atmWithdrawals'] ?? true,
        'deliveryAddress': c['deliveryAddress'],
      });
    }

    final migratedDeposits = <Map<String, dynamic>>[];
    for (final rawDep in (v1['scheduledDeposits'] as List? ?? [])) {
      final d = rawDep as Map<String, dynamic>;
      final amtCentimes = d.containsKey('amountCentimes')
          ? (d['amountCentimes'] as num).toInt()
          : Money.fromLegacyMajor((d['amount'] as num?) ?? 0);
      migratedDeposits.add({
        'id': d['id'] ?? _uuid.v4(),
        'amountCentimes': amtCentimes,
        'currency': d['currency'] ?? 'USD',
        'frequency': d['frequency'] ?? 'Monthly',
        'dayOfMonth': d['dayOfMonth'] ?? 1,
        'goalName': d['goalName'] ?? 'Savings',
        'active': d['active'] ?? true,
      });
    }

    final vaultsByUserId = <String, dynamic>{};
    if (activeUserId != null) {
      vaultsByUserId[activeUserId] = {
        'selectedCurrency': v1['selectedCurrency'] ?? 'USD',
        'balancesCentimes': balancesCentimes,
        'transactions': migratedTxs,
        'cards': migratedCards,
        'contacts': v1['contacts'] ?? [],
        'scheduledDeposits': migratedDeposits,
        'notifications': v1['notifications'] ?? [],
        'idempotencyRegistry': <String, String>{},
      };
    }

    return {
      'schemaVersion': currentSchemaVersion,
      'hasSeenOnboarding': v1['hasSeenOnboarding'] ?? false,
      'isAuthenticated': v1['isAuthenticated'] ?? false,
      'localeCode': v1['localeCode'] ?? 'en',
      'activeUserId': activeUserId,
      'registeredUsers': migratedUsers,
      'vaultsByUserId': vaultsByUserId,
      'notificationsEnabled': v1['notificationsEnabled'] ?? true,
      'biometricsEnabled': v1['biometricsEnabled'] ?? false,
    };
  }

  static String? _tryDecodeLegacyBase64Password(String encoded) {
    try {
      final text = utf8.decode(base64Decode(encoded));
      if (text.startsWith('finease::')) {
        return text.substring('finease::'.length);
      }
    } catch (_) {
      // Not legacy base64 format
    }
    return null;
  }
}
