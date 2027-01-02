/// Abstract online subscription billing provider behind a Dart interface.
abstract class SubscriptionService {
  bool get isDemo;

  Future<bool> chargeSubscription({
    required String subscriptionId,
    required String serviceName,
    required int amountCentimes,
    required String currency,
    required String idempotencyKey,
  });
}

/// Mock demo subscription provider. Never moves real money.
class MockSubscriptionService implements SubscriptionService {
  const MockSubscriptionService();

  @override
  bool get isDemo => true;

  @override
  Future<bool> chargeSubscription({
    required String subscriptionId,
    required String serviceName,
    required int amountCentimes,
    required String currency,
    required String idempotencyKey,
  }) async {
    return amountCentimes > 0;
  }
}
