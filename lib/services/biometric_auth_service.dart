/// Abstraction for device biometric authentication (Face ID / Fingerprint).
///
/// Replace [MockBiometricAuthService] with a hardware-backed implementation
/// when integrating a real biometric plugin.
abstract class BiometricAuthService {
  bool get isDemo;

  Future<bool> isAvailable();

  Future<bool> authenticate({required String reason});
}

/// On-device DEMO biometric authenticator (no hardware biometric prompt).
class MockBiometricAuthService implements BiometricAuthService {
  final bool available;
  final bool shouldSucceed;

  const MockBiometricAuthService({
    this.available = true,
    this.shouldSucceed = true,
  });

  @override
  bool get isDemo => true;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate({required String reason}) async {
    if (!available) return false;
    return shouldSucceed;
  }
}
