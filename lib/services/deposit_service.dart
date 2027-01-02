import 'dart:math';

import 'package:uuid/uuid.dart';

import '../data/models.dart';

/// Abstraction for Algerian deposit flows (Bank transfer RIB, BaridiMob RIP,
/// and linked Edahabia/CIB OTP deposits).
abstract class DepositService {
  bool get isDemo;

  String generateReference();

  Future<DepositRequest> createPendingDeposit({
    required String userId,
    required DepositMethod method,
    required String providerName,
    required String destinationAccount20,
    required String reference,
    required int amountCentimes,
    required String currency,
    required String receiptPath,
  });
}

/// On-device DEMO deposit service (no real bank or BaridiMob integration).
class MockDepositService implements DepositService {
  static const _uuid = Uuid();
  final DateTime Function() _now;

  MockDepositService({DateTime Function()? now}) : _now = now ?? DateTime.now;

  @override
  bool get isDemo => true;

  @override
  String generateReference() {
    final rng = Random.secure();
    final digits = List.generate(6, (_) => rng.nextInt(10)).join();
    return 'FIN-DEP-$digits';
  }

  @override
  Future<DepositRequest> createPendingDeposit({
    required String userId,
    required DepositMethod method,
    required String providerName,
    required String destinationAccount20,
    required String reference,
    required int amountCentimes,
    required String currency,
    required String receiptPath,
  }) async {
    if (amountCentimes <= 0) {
      throw ArgumentError('Deposit amount must be positive');
    }
    if (receiptPath.trim().isEmpty) {
      throw ArgumentError('Transfer receipt is required');
    }
    return DepositRequest(
      id: 'dep_${_uuid.v4()}',
      userId: userId,
      method: method,
      providerName: providerName,
      destinationAccount20: destinationAccount20,
      reference: reference,
      amountCentimes: amountCentimes,
      currency: currency,
      receiptPath: receiptPath.trim(),
      status: DepositStatus.pending,
      createdAt: _now(),
    );
  }
}
