import 'package:finease/core/theme/app_theme.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/qr/demo_merchant_qr_screen.dart';
import 'package:finease/features/qr/scan_to_pay_screen.dart';
import 'package:finease/services/secret_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Step 12 — Scan to Pay & Demo Merchant QR (Feature C)', () {
    test('static & dynamic merchant QR pay atomically, deduplicate, and refund on failure',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      const dynamicMerchant = FineaseQrPayload(
        kind: 'merchant',
        identifier: 'MRC-DZ-1042',
        displayName: 'Café Casbah Algiers (Demo)',
        amountCentimes: 125000,
        currency: 'DZD',
      );
      final parsedDyn = FineaseQrPayload.tryParse(dynamicMerchant.encode());
      expect(parsedDyn, isNotNull);
      expect(parsedDyn!.isDynamic, isTrue);
      expect(parsedDyn.amountCentimes, 125000);

      final startDzd = store.balancesCentimes['DZD']!;
      final ok = await store.payMerchantQr(
        merchantPayload: parsedDyn,
        amountCentimes: parsedDyn.amountCentimes!,
        idempotencyKey: 'qr_pay_1',
      );
      expect(ok.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 125000);

      // Duplicate tap never double-charges
      final dup = await store.payMerchantQr(
        merchantPayload: parsedDyn,
        amountCentimes: parsedDyn.amountCentimes!,
        idempotencyKey: 'qr_pay_1',
      );
      expect(dup.wasDuplicate, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 125000);

      // Provider failure automatically refunds
      const staticMerchant = FineaseQrPayload(
        kind: 'merchant',
        identifier: 'MRC-DZ-2088',
        displayName: 'Marché El-Bahia Oran (Demo)',
        currency: 'DZD',
      );
      expect(staticMerchant.isDynamic, isFalse);
      final beforeFail = store.balancesCentimes['DZD']!;
      final failed = await store.payMerchantQr(
        merchantPayload: staticMerchant,
        amountCentimes: 200000,
        idempotencyKey: 'qr_pay_fail',
        simulateProviderFailure: true,
      );
      expect(failed.refunded, isTrue);
      expect(store.balancesCentimes['DZD'], beforeFail);
    });

    testWidgets('ScanToPayScreen shows merchant & amount before confirm and DemoMerchantQrScreen renders QR in Arabic RTL at 375x812',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      const dynPayload = FineaseQrPayload(
        kind: 'merchant',
        identifier: 'MRC-DZ-1042',
        displayName: 'Café Casbah Algiers (Demo)',
        amountCentimes: 125000,
        currency: 'DZD',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: ScanToPayScreen(initialRawQr: dynPayload.encode()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Café Casbah Algiers (Demo)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: DemoMerchantQrScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
