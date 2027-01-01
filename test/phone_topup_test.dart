import 'package:finease/data/app_store.dart';
import 'package:finease/data/models.dart';
import 'package:finease/features/topup/phone_topup_screen.dart';
import 'package:finease/services/secret_storage.dart';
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

  group('Algerian mobile phone top-up (Mobilis/Djezzy/Ooredoo)', () {
    test('detects Mobilis (06), Djezzy (07), and Ooredoo (05) across local and +213 formats',
        () {
      expect(
        PhoneTopUpService.detectOperator('0661 22 33 44'),
        MobileOperator.mobilis,
      );
      expect(
        PhoneTopUpService.detectOperator('+213 661 22 33 44'),
        MobileOperator.mobilis,
      );
      expect(
        PhoneTopUpService.detectOperator('0770 11 22 33'),
        MobileOperator.djezzy,
      );
      expect(
        PhoneTopUpService.detectOperator('00213 770 11 22 33'),
        MobileOperator.djezzy,
      );
      expect(
        PhoneTopUpService.detectOperator('0550 99 88 77'),
        MobileOperator.ooredoo,
      );
      expect(
        PhoneTopUpService.detectOperator('+213 550 99 88 77'),
        MobileOperator.ooredoo,
      );
      expect(PhoneTopUpService.detectOperator('021 45 67 89'), isNull);
      expect(PhoneTopUpService.isValidMobile('0661223344'), isTrue);
      expect(PhoneTopUpService.isValidMobile('066122'), isFalse);
    });

    test('executes recharge in DZD centimes, deduplicates double-tap, and auto-refunds on failure',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;

      // Invalid mobile rejected
      final bad = await store.executePhoneTopUp(
        rawPhone: '021456789',
        amountCentimes: 50000,
      );
      expect(bad.success, isFalse);
      expect(bad.errorCode, 'invalid_phone');

      // Valid Djezzy top-up (1,000.00 DZD = 100000 centimes)
      final r1 = await store.executePhoneTopUp(
        rawPhone: '+213 770 11 22 33',
        amountCentimes: 100000,
        idempotencyKey: 'idem_top_djezzy_1',
      );
      expect(r1.success, isTrue);
      expect(r1.transaction!.title, 'Djezzy Top-Up');
      expect(store.balancesCentimes['DZD'], startDzd - 100000);

      // Duplicate idempotency key does not double-charge
      final dup = await store.executePhoneTopUp(
        rawPhone: '+213 770 11 22 33',
        amountCentimes: 100000,
        idempotencyKey: 'idem_top_djezzy_1',
      );
      expect(dup.wasDuplicate, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 100000);

      // Provider failure auto-refunds exact amount
      final fail = await store.executePhoneTopUp(
        rawPhone: '0550 99 88 77',
        amountCentimes: 50000,
        simulateProviderFailure: true,
      );
      expect(fail.success, isFalse);
      expect(fail.refunded, isTrue);
      expect(fail.refundTransaction!.type, TxType.refund);
      expect(store.balancesCentimes['DZD'], startDzd - 100000);
    });
  });

  group('PhoneTopUpScreen UI (Arabic RTL at 375x812)', () {
    testWidgets('auto-detects operator as user types in Arabic RTL without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      await store.setLocale('ar');

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: PhoneTopUpScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '0661223344');
      await tester.pumpAndSettle();
      expect(find.textContaining('Mobilis (06)'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '0770112233');
      await tester.pumpAndSettle();
      expect(find.textContaining('Djezzy (07)'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '0550998877');
      await tester.pumpAndSettle();
      expect(find.textContaining('Ooredoo (05)'), findsOneWidget);
    });
  });
}
