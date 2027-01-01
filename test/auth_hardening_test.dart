import 'package:finease/data/app_store.dart';
import 'package:finease/features/auth/login_screen.dart';
import 'package:finease/services/biometric_auth_service.dart';
import 'package:finease/services/otp_service.dart';
import 'package:finease/services/secret_storage.dart';
import 'package:finease/shared/widgets/finease_widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Phone + OTP login (keeping Email + Password intact)', () {
    test('normalizes Algerian local and international phone numbers', () {
      expect(OtpService.normalizePhone('0555 23 45 67'), '+213555234567');
      expect(OtpService.normalizePhone('0661-11-22-33'), '+213661112233');
      expect(OtpService.normalizePhone('00213 770 00 11 22'), '+213770001122');
      expect(OtpService.normalizePhone('+213 555 23 45 67'), '+213555234567');

      expect(OtpService.isValidPhone('0555 23 45 67'), isTrue);
      expect(OtpService.isValidPhone('+213 661 22 33 44'), isTrue);
      expect(OtpService.isValidPhone('123'), isFalse);
      expect(OtpService.isValidPhone(''), isFalse);
    });

    test('verifies OTP, enforces expiry and attempt limits, and preserves email login',
        () async {
      var now = DateTime(2027, 1, 1, 12, 0, 0);
      final secrets = InMemorySecretStorage();
      final otp = MockOtpService(
        now: () => now,
        fixedCodeForTesting: '847291',
      );
      final store = AppStore(
        secrets: secrets,
        otpService: otp,
        now: () => now,
      );
      addTearDown(store.dispose);
      await store.init();

      // Unregistered phone fails gracefully
      expect(await store.requestPhoneLoginOtp('0770 99 88 77'), isNull);

      // Registered demo phone works even in Algerian local 0555... format
      final challenge = await store.requestPhoneLoginOtp('0555 23 45 67');
      expect(challenge, isNotNull);
      expect(challenge!.normalizedPhone, '+213555234567');
      expect(challenge.demoCode, '847291');

      // Wrong code fails; 3 wrong codes invalidate challenge
      expect(
        await store.verifyPhoneLoginOtp(
          rawPhone: '0555 23 45 67',
          challengeId: challenge.challengeId,
          code: '000000',
        ),
        'otp_invalid',
      );
      expect(
        await store.verifyPhoneLoginOtp(
          rawPhone: '0555 23 45 67',
          challengeId: challenge.challengeId,
          code: '111111',
        ),
        'otp_invalid',
      );
      expect(
        await store.verifyPhoneLoginOtp(
          rawPhone: '0555 23 45 67',
          challengeId: challenge.challengeId,
          code: '222222',
        ),
        'otp_too_many',
      );

      // Expired OTP rejected after 2-minute TTL
      final challenge2 = await store.requestPhoneLoginOtp('+213 555 23 45 67');
      now = now.add(const Duration(minutes: 3));
      expect(
        await store.verifyPhoneLoginOtp(
          rawPhone: '+213 555 23 45 67',
          challengeId: challenge2!.challengeId,
          code: '847291',
        ),
        'otp_expired',
      );

      // Fresh valid OTP logs user in
      final challenge3 = await store.requestPhoneLoginOtp('0555234567');
      final err = await store.verifyPhoneLoginOtp(
        rawPhone: '0555234567',
        challengeId: challenge3!.challengeId,
        code: '847291',
      );
      expect(err, isNull);
      expect(store.isAuthenticated, isTrue);
      expect(store.user!.email, 'john.doe@finease.com');

      // Email + password login still works after logout
      await store.logout();
      expect(await store.login('john.doe@finease.com', 'Password123!'), isNull);
      expect(store.isAuthenticated, isTrue);
    });
  });

  group('6-digit transaction PIN & 3-attempt lockout', () {
    test('enforces 6-digit format, locks after 3 wrong attempts, persists lock, unlocks after cooldown',
        () async {
      var now = DateTime(2027, 1, 1, 14, 0, 0);
      final secrets = InMemorySecretStorage();
      final store = AppStore(secrets: secrets, now: () => now);
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      // Rejects non-6-digit PINs
      expect(await store.setPin('1234'), isFalse);
      expect(await store.setPin('12345'), isFalse);
      expect(await store.setPin('abcdef'), isFalse);
      expect(await store.setPin('654321'), isTrue);

      // 1st wrong attempt -> 2 left
      final r1 = await store.verifyPinDetailed('000000');
      expect(r1.success, isFalse);
      expect(r1.locked, isFalse);
      expect(r1.attemptsRemaining, 2);

      // 2nd wrong attempt -> 1 left
      final r2 = await store.verifyPinDetailed('111111');
      expect(r2.success, isFalse);
      expect(r2.locked, isFalse);
      expect(r2.attemptsRemaining, 1);

      // 3rd wrong attempt -> locked for 5 minutes
      final r3 = await store.verifyPinDetailed('222222');
      expect(r3.success, isFalse);
      expect(r3.locked, isTrue);
      expect(r3.attemptsRemaining, 0);
      expect(store.isPinLocked, isTrue);

      // Even the correct PIN is rejected while locked
      final rLocked = await store.verifyPinDetailed('654321');
      expect(rLocked.success, isFalse);
      expect(rLocked.locked, isTrue);

      // Lockout survives app restart (reloaded from SharedPreferences)
      final reloaded = AppStore(secrets: secrets, now: () => now);
      addTearDown(reloaded.dispose);
      await reloaded.init();
      expect(reloaded.isPinLocked, isTrue);
      expect((await reloaded.verifyPinDetailed('654321')).locked, isTrue);

      // Advance clock past 5-minute lock window -> unlocks and succeeds
      now = now.add(const Duration(minutes: 6));
      expect(reloaded.isPinLocked, isFalse);
      final rOk = await reloaded.verifyPinDetailed('654321');
      expect(rOk.success, isTrue);
      expect(rOk.locked, isFalse);
      expect(reloaded.user!.failedPinAttempts, 0);
    });
  });

  group('Optional biometrics & auto-logout', () {
    test('biometrics toggle respects availability/auth and cannot bypass PIN lock',
        () async {
      var now = DateTime(2027, 1, 1, 15, 0, 0);
      final secrets = InMemorySecretStorage();

      // Unavailable biometrics cannot be enabled
      final unavailableStore = AppStore(
        secrets: secrets,
        biometrics: const MockBiometricAuthService(available: false),
        now: () => now,
      );
      addTearDown(unavailableStore.dispose);
      await unavailableStore.init();
      await unavailableStore.loginAsDemo();
      expect(
        await unavailableStore.toggleBiometrics(true, reason: 'Enable'),
        isFalse,
      );
      expect(unavailableStore.biometricsEnabled, isFalse);

      // Available demo biometrics enables cleanly
      final store = AppStore(
        secrets: secrets,
        biometrics: const MockBiometricAuthService(
          available: true,
          shouldSucceed: true,
        ),
        now: () => now,
      );
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      expect(await store.toggleBiometrics(true, reason: 'Enable'), isTrue);
      expect(store.biometricsEnabled, isTrue);
      expect(
        await store.authenticateWithBiometrics(reason: 'Authorize'),
        isTrue,
      );

      // Lock PIN via 3 wrong attempts -> biometrics must NOT bypass PIN lock
      await store.verifyPinDetailed('000000');
      await store.verifyPinDetailed('000000');
      await store.verifyPinDetailed('000000');
      expect(store.isPinLocked, isTrue);
      expect(
        await store.authenticateWithBiometrics(reason: 'Authorize'),
        isFalse,
      );
    });

    test('auto-logout logs out after inactivity and resets on user activity',
        () async {
      var now = DateTime(2027, 1, 1, 16, 0, 0);
      final store = AppStore(
        secrets: InMemorySecretStorage(),
        now: () => now,
      );
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      await store.setAutoLogoutMinutes(5);

      // 4 minutes elapsed -> still logged in
      now = now.add(const Duration(minutes: 4));
      expect(await store.checkInactivityTimeout(), isFalse);
      expect(store.isAuthenticated, isTrue);

      // User interacts -> resets timer
      store.recordUserActivity();
      now = now.add(const Duration(minutes: 4));
      expect(await store.checkInactivityTimeout(), isFalse);
      expect(store.isAuthenticated, isTrue);

      // Another 2 minutes (total 6 min since last activity) -> auto-logged out!
      now = now.add(const Duration(minutes: 2));
      expect(await store.checkInactivityTimeout(), isTrue);
      expect(store.isAuthenticated, isFalse);
      expect(store.user, isNull);
      expect(store.sessionTimedOut, isTrue);
      expect(store.balancesCentimes, isEmpty);

      // Auto-logout disabled (0 min) -> never times out
      await store.loginAsDemo();
      await store.setAutoLogoutMinutes(0);
      now = now.add(const Duration(hours: 2));
      expect(await store.checkInactivityTimeout(), isFalse);
      expect(store.isAuthenticated, isTrue);
    });
  });

  group('Auth UI widgets (EN & Arabic RTL at 375x812)', () {
    testWidgets('LoginScreen Phone + OTP flow works in Arabic RTL without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final otp = MockOtpService(fixedCodeForTesting: '619420');
      final store = AppStore(
        secrets: InMemorySecretStorage(),
        otpService: otp,
      );
      addTearDown(store.dispose);
      await store.init();
      await store.setLocale('ar');

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Phone + OTP tab in Arabic RTL
      expect(find.text('البريد الإلكتروني'), findsAtLeastNWidgets(1));
      await tester.tap(find.text('الهاتف + OTP'));
      await tester.pumpAndSettle();

      // Enter Algerian phone number & send OTP
      await tester.enterText(find.byType(TextField), '0555 23 45 67');
      await tester.pumpAndSettle();
      await tester.tap(find.text('إرسال الرمز'));
      await tester.pumpAndSettle();

      // Demo SMS OTP banner appears with code 619420
      expect(find.textContaining('619420'), findsOneWidget);

      // Enter OTP & complete login
      await tester.enterText(find.byType(TextField), '619420');
      await tester.pumpAndSettle();
      await tester.tap(find.text('تسجيل الدخول'));
      await tester.pumpAndSettle();

      expect(store.isAuthenticated, isTrue);
      expect(store.user!.email, 'john.doe@finease.com');
    });

    testWidgets('6-digit PIN sheet locks after 3 wrong attempts and supports biometrics',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(
        secrets: InMemorySecretStorage(),
        biometrics: const MockBiometricAuthService(
          available: true,
          shouldSucceed: true,
        ),
      );
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      await store.toggleBiometrics(true, reason: 'Enable');

      bool? verified;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      verified = await showPasscodeVerificationSheet(
                        ctx,
                        onVerifyDetailed: store.verifyPinDetailed,
                        isLocked: store.isPinLocked,
                        lockRemaining: store.pinLockRemaining,
                        biometricsAvailable: store.biometricsEnabled,
                        onBiometricUnlock: () =>
                            store.authenticateWithBiometrics(reason: 'Test'),
                      );
                    },
                    child: const Text('Open PIN'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Open sheet & verify biometric button unlocks
      await tester.tap(find.text('Open PIN'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.fingerprint_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.fingerprint_rounded));
      await tester.pumpAndSettle();
      expect(verified, isTrue);

      // Open again and enter 3 wrong 6-digit PINs -> locks out
      verified = null;
      await tester.tap(find.text('Open PIN'));
      await tester.pumpAndSettle();

      Future<void> enterSix(String digit) async {
        for (int i = 0; i < 6; i++) {
          await tester.tap(find.text(digit).last);
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      await enterSix('9');
      expect(find.textContaining('2'), findsWidgets);
      await enterSix('8');
      expect(find.textContaining('1'), findsWidgets);
      await enterSix('7');
      expect(find.text('PIN temporarily locked'), findsOneWidget);
      expect(store.isPinLocked, isTrue);
      // Biometric button hidden once PIN is locked
      expect(find.byIcon(Icons.fingerprint_rounded), findsNothing);
    });
  });
}
