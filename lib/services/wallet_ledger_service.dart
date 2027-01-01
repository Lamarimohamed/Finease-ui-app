import 'package:uuid/uuid.dart';

import '../core/money/money.dart';
import '../data/models.dart';

/// Result returned by atomic [WalletLedgerService] operations.
class LedgerResult {
  final bool success;
  final bool wasDuplicate;
  final bool refunded;
  final AppTransaction? transaction;
  final AppTransaction? refundTransaction;
  final String? errorCode;

  const LedgerResult({
    required this.success,
    this.wasDuplicate = false,
    this.refunded = false,
    this.transaction,
    this.refundTransaction,
    this.errorCode,
  });
}

/// Callback representing an external mock provider call (bills, top-up, bank, card).
///
/// Return `true` if provider accepted the operation, or `false` / throw on failure.
typedef ExternalProviderCall = Future<bool> Function();

/// Server-side wallet ledger contract.
///
/// In production this is backed by an authenticated backend performing atomic
/// database transactions. The local [MockWalletLedgerService] implements the
/// exact same contract for offline/demo development.
abstract class WalletLedgerService {
  /// Indicates whether this implementation is a local on-device demo ledger.
  bool get isDemo;

  Future<LedgerResult> executeTopUp({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required int amountCentimes,
    required String currency,
    required String methodLabel,
    required String idempotencyKey,
  });

  Future<LedgerResult> executeTransfer({
    required String actorUserId,
    required String sourceUserId,
    required UserVault sourceVault,
    required String recipientName,
    required String recipientAccount,
    required int amountCentimes,
    required String currency,
    required String idempotencyKey,
    String? note,
    bool isOwnTransfer = false,
  });

  Future<LedgerResult> executeExchange({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required String fromCode,
    required String toCode,
    required int fromAmountCentimes,
    required String idempotencyKey,
  });

  /// Atomic payment with external provider execution and automatic refund on failure:
  /// 1. Validates user ownership, idempotency key, and balance.
  /// 2. Debits balance atomically.
  /// 3. Invokes [providerCall].
  /// 4. On provider error/false, immediately credits back [amountCentimes] and
  ///    records a [TxType.refund] transaction so funds are never lost.
  Future<LedgerResult> executeExternalPayment({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required int amountCentimes,
    required String currency,
    required String title,
    required String subtitle,
    required TxCategory category,
    required String idempotencyKey,
    required ExternalProviderCall providerCall,
    String? note,
  });

  /// Credits an incoming P2P transfer atomically and records a notification
  /// containing the sender's name and formatted amount.
  Future<LedgerResult> executeIncomingTransfer({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required String senderName,
    required int amountCentimes,
    required String currency,
    required String idempotencyKey,
    String? note,
  });
}

/// On-device DEMO ledger enforcing integer centimes, per-user ownership checks,
/// idempotency keys, atomic copy-on-write updates, and automatic refund on
/// failed external provider calls.
///
/// NOTE: Runs on device — NOT real server-side security. Designed behind
/// [WalletLedgerService] so a real backend can replace it cleanly.
class MockWalletLedgerService implements WalletLedgerService {
  static const _uuid = Uuid();

  @override
  bool get isDemo => true;

  void _assertOwner(String actorUserId, String targetUserId) {
    if (actorUserId.isEmpty || actorUserId != targetUserId) {
      throw StateError('Unauthorized: user cannot access another user vault.');
    }
  }

  AppTransaction? _findExistingByKey(UserVault vault, String idempotencyKey) {
    final txId = vault.idempotencyRegistry[idempotencyKey];
    if (txId == null) return null;
    for (final tx in vault.transactions) {
      if (tx.id == txId) return tx;
    }
    return null;
  }

  @override
  Future<LedgerResult> executeTopUp({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required int amountCentimes,
    required String currency,
    required String methodLabel,
    required String idempotencyKey,
  }) async {
    _assertOwner(actorUserId, targetUserId);
    if (amountCentimes <= 0) {
      return const LedgerResult(success: false, errorCode: 'invalid_amount');
    }

    final existing = _findExistingByKey(vault, idempotencyKey);
    if (existing != null) {
      return LedgerResult(
        success: true,
        wasDuplicate: true,
        transaction: existing,
      );
    }

    // Atomic balance update + ledger append
    final current = vault.balancesCentimes[currency] ?? 0;
    final tx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.topUp,
      category: TxCategory.topUps,
      title: 'Top up account',
      subtitle: methodLabel,
      amountCentimes: amountCentimes,
      currency: currency,
      date: DateTime.now(),
      idempotencyKey: idempotencyKey,
    );

    vault.balancesCentimes[currency] = current + amountCentimes;
    vault.transactions.insert(0, tx);
    vault.idempotencyRegistry[idempotencyKey] = tx.id;
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Account topped up',
        body:
            '+${Money.format(amountCentimes, Currency.byCode(currency))} via $methodLabel',
        date: tx.date,
      ),
    );
    return LedgerResult(success: true, transaction: tx);
  }

  @override
  Future<LedgerResult> executeTransfer({
    required String actorUserId,
    required String sourceUserId,
    required UserVault sourceVault,
    required String recipientName,
    required String recipientAccount,
    required int amountCentimes,
    required String currency,
    required String idempotencyKey,
    String? note,
    bool isOwnTransfer = false,
  }) async {
    _assertOwner(actorUserId, sourceUserId);
    if (amountCentimes <= 0) {
      return const LedgerResult(success: false, errorCode: 'invalid_amount');
    }

    final existing = _findExistingByKey(sourceVault, idempotencyKey);
    if (existing != null) {
      return LedgerResult(
        success: true,
        wasDuplicate: true,
        transaction: existing,
      );
    }

    final available = sourceVault.balancesCentimes[currency] ?? 0;
    if (amountCentimes > available) {
      return const LedgerResult(
        success: false,
        errorCode: 'insufficient_funds',
      );
    }

    final now = DateTime.now();
    final tx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.transferOut,
      category: TxCategory.transfers,
      title: recipientName,
      subtitle: isOwnTransfer
          ? 'Own transfer • $recipientAccount'
          : 'Standard transfer',
      amountCentimes: -amountCentimes,
      currency: currency,
      date: now,
      note: note,
      idempotencyKey: idempotencyKey,
    );

    sourceVault.balancesCentimes[currency] = available - amountCentimes;
    sourceVault.transactions.insert(0, tx);
    sourceVault.idempotencyRegistry[idempotencyKey] = tx.id;

    if (!isOwnTransfer &&
        !sourceVault.contacts.any((c) => c.accountNumber == recipientAccount)) {
      sourceVault.contacts.insert(
        0,
        Contact(
          id: _uuid.v4(),
          name: recipientName,
          accountNumber: recipientAccount,
          bank: 'Finease Demo',
        ),
      );
    }

    sourceVault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Transfer sent',
        body:
            '${Money.format(amountCentimes, Currency.byCode(currency))} sent to $recipientName',
        date: now,
      ),
    );
    return LedgerResult(success: true, transaction: tx);
  }

  @override
  Future<LedgerResult> executeExchange({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required String fromCode,
    required String toCode,
    required int fromAmountCentimes,
    required String idempotencyKey,
  }) async {
    _assertOwner(actorUserId, targetUserId);
    if (fromAmountCentimes <= 0 || fromCode == toCode) {
      return const LedgerResult(success: false, errorCode: 'invalid_amount');
    }

    final existing = _findExistingByKey(vault, idempotencyKey);
    if (existing != null) {
      return LedgerResult(
        success: true,
        wasDuplicate: true,
        transaction: existing,
      );
    }

    final available = vault.balancesCentimes[fromCode] ?? 0;
    if (fromAmountCentimes > available) {
      return const LedgerResult(
        success: false,
        errorCode: 'insufficient_funds',
      );
    }

    final toAmountCentimes = Money.convertCentimes(
      amountCentimes: fromAmountCentimes,
      fromCode: fromCode,
      toCode: toCode,
    );
    if (toAmountCentimes <= 0) {
      return const LedgerResult(success: false, errorCode: 'amount_too_small');
    }

    final now = DateTime.now();
    final rateLabel = Currency.displayRate(fromCode, toCode).toStringAsFixed(4);
    final outTx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.exchange,
      category: TxCategory.exchange,
      title: '$fromCode → $toCode',
      subtitle: 'Rate: 1 $fromCode = $rateLabel $toCode',
      amountCentimes: -fromAmountCentimes,
      currency: fromCode,
      date: now,
      idempotencyKey: idempotencyKey,
    );
    final inTx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.exchange,
      category: TxCategory.exchange,
      title: '$fromCode → $toCode',
      subtitle: 'Converted from $fromCode',
      amountCentimes: toAmountCentimes,
      currency: toCode,
      date: now,
    );

    vault.balancesCentimes[fromCode] = available - fromAmountCentimes;
    vault.balancesCentimes[toCode] =
        (vault.balancesCentimes[toCode] ?? 0) + toAmountCentimes;
    vault.transactions.insert(0, inTx);
    vault.transactions.insert(0, outTx);
    vault.idempotencyRegistry[idempotencyKey] = outTx.id;
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Currency exchanged',
        body:
            'Converted ${Money.format(fromAmountCentimes, Currency.byCode(fromCode))} to ${Money.format(toAmountCentimes, Currency.byCode(toCode))}',
        date: now,
      ),
    );
    return LedgerResult(success: true, transaction: outTx);
  }

  @override
  Future<LedgerResult> executeExternalPayment({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required int amountCentimes,
    required String currency,
    required String title,
    required String subtitle,
    required TxCategory category,
    required String idempotencyKey,
    required ExternalProviderCall providerCall,
    String? note,
  }) async {
    _assertOwner(actorUserId, targetUserId);
    if (amountCentimes <= 0) {
      return const LedgerResult(success: false, errorCode: 'invalid_amount');
    }

    final existing = _findExistingByKey(vault, idempotencyKey);
    if (existing != null) {
      return LedgerResult(
        success: existing.status == 'completed',
        wasDuplicate: true,
        refunded: existing.status == 'refunded',
        transaction: existing,
      );
    }

    final available = vault.balancesCentimes[currency] ?? 0;
    if (amountCentimes > available) {
      return const LedgerResult(
        success: false,
        errorCode: 'insufficient_funds',
      );
    }

    // Step 1: Atomic debit (pending while provider processes)
    final now = DateTime.now();
    final debitTx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.cardPayment,
      category: category,
      title: title,
      subtitle: subtitle,
      amountCentimes: -amountCentimes,
      currency: currency,
      date: now,
      note: note,
      status: 'pending',
      idempotencyKey: idempotencyKey,
    );
    vault.balancesCentimes[currency] = available - amountCentimes;
    vault.transactions.insert(0, debitTx);
    vault.idempotencyRegistry[idempotencyKey] = debitTx.id;

    // Step 2: Execute external provider call
    bool providerOk = false;
    try {
      providerOk = await providerCall();
    } catch (_) {
      providerOk = false;
    }

    // Step 3: Commit or automatically refund atomically
    if (providerOk) {
      final completed = debitTx.copyWith(status: 'completed');
      final idx = vault.transactions.indexWhere((t) => t.id == debitTx.id);
      if (idx >= 0) vault.transactions[idx] = completed;
      return LedgerResult(success: true, transaction: completed);
    } else {
      final refundedOrig = debitTx.copyWith(status: 'refunded');
      final idx = vault.transactions.indexWhere((t) => t.id == debitTx.id);
      if (idx >= 0) vault.transactions[idx] = refundedOrig;

      final refundTx = AppTransaction(
        id: _uuid.v4(),
        type: TxType.refund,
        category: category,
        title: 'Refund: $title',
        subtitle: 'Automatic refund (provider failed)',
        amountCentimes: amountCentimes,
        currency: currency,
        date: DateTime.now(),
        status: 'completed',
      );
      vault.balancesCentimes[currency] =
          (vault.balancesCentimes[currency] ?? 0) + amountCentimes;
      vault.transactions.insert(0, refundTx);
      vault.notifications.insert(
        0,
        AppNotification(
          id: _uuid.v4(),
          title: 'Automatic refund',
          body:
              '${Money.format(amountCentimes, Currency.byCode(currency))} refunded after $title failed.',
          date: refundTx.date,
        ),
      );
      return LedgerResult(
        success: false,
        refunded: true,
        transaction: refundedOrig,
        refundTransaction: refundTx,
        errorCode: 'provider_failed_refunded',
      );
    }
  }

  @override
  Future<LedgerResult> executeIncomingTransfer({
    required String actorUserId,
    required String targetUserId,
    required UserVault vault,
    required String senderName,
    required int amountCentimes,
    required String currency,
    required String idempotencyKey,
    String? note,
  }) async {
    _assertOwner(actorUserId, targetUserId);
    if (amountCentimes <= 0) {
      return const LedgerResult(success: false, errorCode: 'invalid_amount');
    }

    final existing = _findExistingByKey(vault, idempotencyKey);
    if (existing != null) {
      return LedgerResult(
        success: true,
        wasDuplicate: true,
        transaction: existing,
      );
    }

    final now = DateTime.now();
    final cur = Currency.byCode(currency);
    final tx = AppTransaction(
      id: _uuid.v4(),
      type: TxType.transferIn,
      category: TxCategory.transfers,
      title: senderName,
      subtitle: 'Incoming transfer',
      amountCentimes: amountCentimes,
      currency: currency,
      date: now,
      note: note,
      idempotencyKey: idempotencyKey,
    );

    vault.balancesCentimes[currency] =
        (vault.balancesCentimes[currency] ?? 0) + amountCentimes;
    vault.transactions.insert(0, tx);
    vault.idempotencyRegistry[idempotencyKey] = tx.id;
    vault.notifications.insert(
      0,
      AppNotification(
        id: _uuid.v4(),
        title: 'Money received from $senderName',
        body:
            '$senderName sent you ${Money.format(amountCentimes, cur)}.',
        date: now,
      ),
    );
    return LedgerResult(success: true, transaction: tx);
  }
}
