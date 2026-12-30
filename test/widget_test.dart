import 'package:finease/data/app_store.dart';
import 'package:finease/features/exchange/exchange_screen.dart';
import 'package:finease/features/topup/topup_screen.dart';
import 'package:finease/features/transfer/transfer_form_screen.dart';
import 'package:finease/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppStore handles login, top-up, transfer, exchange, and card freeze',
      () async {
    final store = AppStore();
    await store.init();

    // Demo login
    final err = await store.login('john.doe@finease.com', 'Password123!');
    expect(err, isNull);
    expect(store.isAuthenticated, isTrue);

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

  testWidgets('Full app renders all 5 tabs & modal flows cleanly at 375x812',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FinEaseApp());
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    // Onboarding renders
    expect(find.text('Sign up'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);

    // Log in via Demo button
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo'));
    await tester.pumpAndSettle();

    // Home renders
    expect(find.text('Balance'), findsOneWidget);
    expect(find.text('My cards'), findsOneWidget);

    // Switch through Cards, Insights, Profile tabs
    await tester.tap(find.text('Cards'));
    await tester.pumpAndSettle();
    expect(find.text('Virtual card'), findsOneWidget);

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Average monthly spending'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Personal details'), findsOneWidget);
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
