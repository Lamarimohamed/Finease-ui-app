import 'package:finease/data/app_store.dart';
import 'package:finease/features/exchange/exchange_screen.dart';
import 'package:finease/features/topup/topup_screen.dart';
import 'package:finease/features/transfer/transfer_form_screen.dart';
import 'package:finease/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppStore handles login, top-up, transfer, exchange, locale, and card freeze',
      () async {
    final store = AppStore();
    await store.init();

    // Demo login
    final err = await store.login('john.doe@finease.com', 'Password123!');
    expect(err, isNull);
    expect(store.isAuthenticated, isTrue);

    // Language toggle persists
    await store.setLocale('ar');
    expect(store.localeCode, 'ar');

    final startUsd = store.balances['USD']!;

    // Top-up
    await store.topUp(
      amount: 500,
      currency: 'USD',
      methodLabel: 'Visa •••• 4242',
    );
    expect(store.balances['USD'], closeTo(startUsd + 500, 0.01));

    // Transfer
    final tx = await store.sendTransfer(
      recipientName: 'Kristin Watson',
      recipientAccount: '851593578426',
      amount: 100,
      currency: 'USD',
    );
    expect(tx, isNotNull);
    expect(store.balances['USD'], closeTo(startUsd + 400, 0.01));

    // Exchange USD -> EUR
    final startEur = store.balances['EUR']!;
    final ex = await store.exchangeCurrency(
      fromCode: 'USD',
      toCode: 'EUR',
      fromAmount: 100,
    );
    expect(ex, isNotNull);
    expect(store.balances['USD'], closeTo(startUsd + 300, 0.01));
    expect(store.balances['EUR'], closeTo(startEur + 85, 0.01));

    // Card freeze & limit update
    final card = store.cards.first;
    expect(card.isFrozen, isFalse);
    await store.toggleFreezeCard(card.id);
    expect(store.cards.first.isFrozen, isTrue);
    await store.updateCardLimit(card.id, 7500);
    expect(store.cards.first.monthlyLimit, 7500);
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

    // Home renders in Arabic RTL
    expect(find.text('الرصيد'), findsOneWidget);
    expect(find.text('بطاقاتي'), findsOneWidget);

    // Switch through Cards, Insights, Profile tabs in Arabic RTL
    await tester.tap(find.text('البطاقات'));
    await tester.pumpAndSettle();
    expect(find.text('بطاقة افتراضية'), findsOneWidget);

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

    final store = AppStore();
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
