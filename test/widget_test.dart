import 'package:finease/data/app_store.dart';
import 'package:finease/features/exchange/exchange_screen.dart';
import 'package:finease/features/topup/topup_screen.dart';
import 'package:finease/features/transfer/transfer_form_screen.dart';
import 'package:finease/main.dart';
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

  test('AppStore handles login, top-up, transfer, exchange, locale, and card freeze',
      () async {
    final store = AppStore(secrets: InMemorySecretStorage());
    await store.init();

    // Demo login
    final err = await store.login('john.doe@finease.com', 'Password123!');
    expect(err, isNull);
    expect(store.isAuthenticated, isTrue);

    // Language toggle persists
    await store.setLocale('ar');
    expect(store.localeCode, 'ar');

    final startUsd = store.balancesCentimes['USD']!;

    // Top-up ($500.00 = 50000 centimes)
    final topUpRes = await store.topUp(
      amountCentimes: 50000,
      currency: 'USD',
      methodLabel: 'Demo Card •••• 4242',
    );
    expect(topUpRes.success, isTrue);
    expect(store.balancesCentimes['USD'], startUsd + 50000);

    // Transfer ($100.00 = 10000 centimes)
    final txRes = await store.sendTransfer(
      recipientName: 'Kristin Watson',
      recipientAccount: '851593578426',
      amountCentimes: 10000,
      currency: 'USD',
    );
    expect(txRes.success, isTrue);
    expect(txRes.transaction, isNotNull);
    expect(store.balancesCentimes['USD'], startUsd + 40000);

    // Exchange $100.00 USD -> EUR (rate 0.85 => €85.00 = 8500 centimes)
    final startEur = store.balancesCentimes['EUR']!;
    final exRes = await store.exchangeCurrency(
      fromCode: 'USD',
      toCode: 'EUR',
      fromAmountCentimes: 10000,
    );
    expect(exRes.success, isTrue);
    expect(exRes.transaction, isNotNull);
    expect(store.balancesCentimes['USD'], startUsd + 30000);
    expect(store.balancesCentimes['EUR'], startEur + 8500);

    // Card freeze & limit update ($7,500.00 = 750000 centimes)
    final card = store.cards.first;
    expect(card.isFrozen, isFalse);
    await store.toggleFreezeCard(card.id);
    expect(store.cards.first.isFrozen, isTrue);
    await store.updateCardLimit(card.id, 750000);
    expect(store.cards.first.monthlyLimitCentimes, 750000);
  });

  testWidgets('Full app renders English & Arabic RTL tabs cleanly at 375x812',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FinEaseApp());
    // Wait for animated splash screen to transition into onboarding
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pumpAndSettle();

    // Onboarding renders in English with Arabic toggle
    expect(find.text('Sign up'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);

    // Toggle to Arabic RTL on Onboarding
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('إنشاء حساب'), findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsOneWidget);

    // Log in via Demo button (in Arabic)
    await tester.tap(find.text('تسجيل الدخول'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تجربة'));
    await tester.pumpAndSettle();

    // Home renders in Arabic RTL with Finease card mark (never Visa)
    expect(find.text('الرصيد'), findsOneWidget);
    expect(find.text('بطاقاتي'), findsOneWidget);
    expect(find.text('Finease'), findsAtLeastNWidgets(1));

    // Switch through Cards, Insights, Profile tabs in Arabic RTL
    await tester.tap(find.text('البطاقات'));
    await tester.pumpAndSettle();
    expect(find.text('بطاقة افتراضية'), findsOneWidget);
    expect(find.text('Finease'), findsAtLeastNWidgets(1));
    // Never leak default PIN in UI text
    expect(find.textContaining('1234'), findsNothing);

    await tester.tap(find.text('التحليلات'));
    await tester.pumpAndSettle();
    expect(find.text('متوسط الإنفاق الشهري'), findsOneWidget);

    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(find.text('المعلومات الشخصية'), findsOneWidget);
  });

  testWidgets('TopUp, TransferForm, and Exchange render without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = AppStore(secrets: InMemorySecretStorage());
    addTearDown(store.dispose);
    await store.init();
    await store.loginAsDemo();

    for (final screen in const [
      TopUpScreen(),
      TransferFormScreen(),
      ExchangeScreen(),
    ]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(home: screen),
        ),
      );
      await tester.pumpAndSettle();
    }
  });
}
