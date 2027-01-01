import 'package:finease/data/app_store.dart';
import 'package:finease/data/models.dart';
import 'package:finease/features/bills/bills_screen.dart';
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

  group('Algérie Télécom ADSL/Fibre & CCP RIP logic', () {
    test('fetches subscriber name & amount for ADSL and Fibre, pays atomically, and auto-refunds on failure',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;

      // Invalid landline returns null
      expect(
        await store.fetchTelecomBill(
          serviceType: TelecomServiceType.adsl,
          lineNumber: '12345',
        ),
        isNull,
      );

      // Fetch Fibre bill -> returns subscriber name & 2,600.00 DZD (260000 centimes)
      final fibreBill = await store.fetchTelecomBill(
        serviceType: TelecomServiceType.fibre,
        lineNumber: '021 45 67 89',
      );
      expect(fibreBill, isNotNull);
      expect(fibreBill!.subscriberName, 'Mohamed Lamari');
      expect(fibreBill.amountCentimes, 260000);

      // Pay Fibre bill with idempotency key
      final pay1 = await store.payTelecomBill(
        bill: fibreBill,
        idempotencyKey: 'idem_fibre_1',
      );
      expect(pay1.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 260000);

      // Duplicate tap does not double-charge
      final payDup = await store.payTelecomBill(
        bill: fibreBill,
        idempotencyKey: 'idem_fibre_1',
      );
      expect(payDup.wasDuplicate, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 260000);

      // Simulated provider failure -> automatic atomic refund
      final adslBill = await store.fetchTelecomBill(
        serviceType: TelecomServiceType.adsl,
        lineNumber: '023 11 22 33',
      );
      expect(adslBill!.subscriberName, 'Amina Benali');
      expect(adslBill.amountCentimes, 160000);

      final failRes = await store.payTelecomBill(
        bill: adslBill,
        simulateProviderFailure: true,
      );
      expect(failRes.success, isFalse);
      expect(failRes.refunded, isTrue);
      expect(failRes.refundTransaction!.type, TxType.refund);
      expect(store.balancesCentimes['DZD'], startDzd - 260000);
    });

    test('validates 20-digit CCP RIP, resolves holder name, transfers atomically, and refunds on failure',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;

      expect(await store.lookupCcpRip('00799999'), isNull);

      final ccp = await store.lookupCcpRip('00799999001234567890');
      expect(ccp, isNotNull);
      expect(ccp!.holderName, 'Yasmine Mansouri');

      final ok = await store.sendCcpTransfer(
        recipient: ccp,
        amountCentimes: 300000, // 3,000.00 DZD
        idempotencyKey: 'idem_ccp_1',
      );
      expect(ok.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 300000);

      final fail = await store.sendCcpTransfer(
        recipient: ccp,
        amountCentimes: 500000,
        simulateProviderFailure: true,
      );
      expect(fail.refunded, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 300000);
    });
  });

  group('BillsScreen UI (EN & Arabic RTL at 375x812)', () {
    testWidgets('fetches subscriber name & amount in Arabic RTL without overflow',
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
            home: BillsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '021456789');
      await tester.pumpAndSettle();
      await tester.tap(find.text('جلب الفاتورة (تجريبي)'));
      await tester.pumpAndSettle();

      expect(find.text('Mohamed Lamari'), findsOneWidget);
      expect(find.textContaining('2,600.00'), findsOneWidget);
    });
  });
}
