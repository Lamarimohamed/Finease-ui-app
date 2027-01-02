import 'package:finease/core/config/algerian_banks_config.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/topup/topup_screen.dart';
import 'package:finease/services/otp_service.dart';
import 'package:finease/services/secret_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Algerian banks JSON config & deposits', () {
    test('loads all 12 Algerian banks and demo BaridiMob RIP from single config file',
        () async {
      final cfg = await AlgerianBanksConfig.load();
      expect(cfg.banks.length, 12);
      expect(cfg.baridiMobDemoRip.length, 20);

      final codes = cfg.banks.map((b) => b.code).toSet();
      expect(
        codes,
        containsAll({
          'BEA',
          'BNA',
          'CPA',
          'BADR',
          'BDL',
          'CNEP',
          'BARAKA',
          'ALSALAM',
          'AGB',
          'SGA',
          'BNPP',
          'TRUST',
        }),
      );
      for (final b in cfg.banks) {
        expect(b.demoRib20.length, 20);
      }
      expect(
        cfg.banks.where((b) => b.matchesQuery('baraka')).single.code,
        'BARAKA',
      );
    });

    test('bank & BaridiMob deposits stay pending until demo admin approves or rejects (never double-credits)',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;

      // Submit Algerian bank deposit -> pending, balance unchanged
      final dep1 = await store.submitManualDeposit(
        method: DepositMethod.algerianBank,
        providerName: 'BEA (Demo)',
        destinationAccount20: '00200012120000123456',
        reference: 'FIN-DEP-100001',
        amountCentimes: 1000000, // 10,000.00 DZD
        currency: 'DZD',
        receiptPath: 'demo://receipt1.jpg',
      );
      expect(dep1, isNotNull);
      expect(dep1!.status, DepositStatus.pending);
      expect(store.balancesCentimes['DZD'], startDzd);

      // Demo admin approves -> balance credited atomically
      final approveRes = await store.reviewDepositDemo(
        depositId: dep1.id,
        approve: true,
      );
      expect(approveRes.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd + 1000000);
      expect(store.depositRequests.first.status, DepositStatus.approved);

      // Approving again is idempotent (never double-credits)
      final dupApprove = await store.reviewDepositDemo(
        depositId: dep1.id,
        approve: true,
      );
      expect(dupApprove.wasDuplicate, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd + 1000000);

      // BaridiMob deposit rejected -> balance unchanged
      final dep2 = await store.submitManualDeposit(
        method: DepositMethod.baridiMob,
        providerName: 'BaridiMob (Demo)',
        destinationAccount20: '00799999004512893401',
        reference: 'FIN-DEP-200002',
        amountCentimes: 500000,
        currency: 'DZD',
        receiptPath: 'demo://receipt2.jpg',
      );
      final rejRes = await store.reviewDepositDemo(
        depositId: dep2!.id,
        approve: false,
      );
      expect(rejRes.success, isFalse);
      expect(store.balancesCentimes['DZD'], startDzd + 1000000);
      expect(
        store.depositRequests.firstWhere((d) => d.id == dep2.id).status,
        DepositStatus.rejected,
      );
    });

    test('linked Edahabia / CIB card deposit requires valid OTP before crediting',
        () async {
      final otp = MockOtpService(fixedCodeForTesting: '314159');
      final store = AppStore(
        secrets: InMemorySecretStorage(),
        otpService: otp,
      );
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;
      final challenge = await store.requestCardDepositOtp();
      expect(challenge!.demoCode, '314159');

      // Wrong OTP rejected
      final bad = await store.confirmCardOtpDeposit(
        cardLabel: 'Edahabia •••• 6011',
        amountCentimes: 400000,
        currency: 'DZD',
        challengeId: challenge.challengeId,
        otpCode: '000000',
      );
      expect(bad.success, isFalse);
      expect(store.balancesCentimes['DZD'], startDzd);

      // Correct OTP credits atomically
      final ok = await store.confirmCardOtpDeposit(
        cardLabel: 'Edahabia •••• 6011',
        amountCentimes: 400000,
        currency: 'DZD',
        challengeId: challenge.challengeId,
        otpCode: '314159',
      );
      expect(ok.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd + 400000);
    });
  });

  group('TopUpScreen Algerian deposit UI (Arabic RTL at 375x812)', () {
    testWidgets('shows Algerian banks (no US banks) and BaridiMob cleanly in Arabic RTL',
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
            home: TopUpScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // US banks completely replaced
      expect(find.textContaining('Chase'), findsNothing);
      expect(find.text('تحويل بنكي جزائري'), findsOneWidget);
      expect(find.text('تحويل بريدي موب (BaridiMob)'), findsOneWidget);

      // Switch to Algerian Bank method -> shows Demo RIB and reference
      await tester.tap(find.text('تحويل بنكي جزائري'));
      await tester.pumpAndSettle();
      expect(find.text('رقم RIB تجريبي (20 رقماً)'), findsOneWidget);
      expect(find.text('المرجع الفريد'), findsOneWidget);
    });
  });
}
