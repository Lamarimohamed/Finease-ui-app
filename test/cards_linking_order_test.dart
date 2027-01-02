import 'package:finease/core/theme/app_theme.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/cards/cards_screen.dart';
import 'package:finease/features/cards/link_card_screen.dart';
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

  group('Step 9 — Card linking (Edahabia/CIB) & physical order tracking', () {
    test('tokenizes Edahabia & CIB via OTP without storing full PAN or CVV',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final ch = await store.requestCardLinkOtp();
      expect(ch, isNotNull);

      // Invalid OTP must be rejected
      final bad = await store.linkExternalCard(
        network: CardNetwork.edahabia,
        bankName: 'Algérie Poste (CCP)',
        rawNumberOrLast4: '6280 5100 1234 9876',
        expiry: '12/29',
        cvv: '789',
        nickname: 'My Edahabia',
        challengeId: ch!.challengeId,
        otpCode: '000000',
      );
      expect(bad.success, isFalse);

      // Valid OTP succeeds and stores only token + last4 + expiry
      final ok = await store.linkExternalCard(
        network: CardNetwork.edahabia,
        bankName: 'Algérie Poste (CCP)',
        rawNumberOrLast4: '6280 5100 1234 9876',
        expiry: '12/29',
        cvv: '789',
        nickname: 'My Edahabia',
        challengeId: ch.challengeId,
        otpCode: ch.demoCode!,
      );
      expect(ok.success, isTrue);
      expect(ok.card, isNotNull);
      expect(ok.card!.last4, '9876');
      expect(ok.card!.token.startsWith('tok_eda_'), isTrue);
      expect(ok.card!.bankName, 'Algérie Poste (CCP)');
      expect(ok.card!.nickname, 'My Edahabia');

      // Verify full PAN and CVV are NEVER written to storage
      final prefs = await SharedPreferences.getInstance();
      final rawState = prefs.getString('finease_mvp_state_v2') ?? '';
      expect(rawState.contains('6280510012349876'), isFalse);
      expect(rawState.contains('6280 5100'), isFalse);
      expect(rawState.contains('"cvv"'), isFalse);
      expect(rawState.contains('tok_eda_'), isTrue);
    });

    test('physical card order status tracks ordered -> producing -> shipped -> delivered',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final card = await store.orderPhysicalCard(
        deliveryAddress: '12 Rue Didouche Mourad, Algiers',
      );
      expect(card, isNotNull);
      expect(card!.orderStatus, CardOrderStatus.ordered);

      expect(
        await store.advancePhysicalCardOrderStatus(card.id),
        CardOrderStatus.producing,
      );
      expect(
        await store.advancePhysicalCardOrderStatus(card.id),
        CardOrderStatus.shipped,
      );
      expect(
        await store.advancePhysicalCardOrderStatus(card.id),
        CardOrderStatus.delivered,
      );
      // Stays delivered on repeated advance
      expect(
        await store.advancePhysicalCardOrderStatus(card.id),
        CardOrderStatus.delivered,
      );
    });

    test('reporting card lost permanently disables channels and prevents unfreeze',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final card = store.cards.first;
      final reported = await store.reportCardLost(card.id);
      expect(reported, isTrue);

      final updated = store.cards.firstWhere((c) => c.id == card.id);
      expect(updated.isLost, isTrue);
      expect(updated.isUsable, isFalse);
      expect(updated.onlinePayments, isFalse);
      expect(updated.contactless, isFalse);
      expect(updated.atmWithdrawals, isFalse);

      // Cannot unfreeze a lost card
      await store.toggleFreezeCard(card.id);
      expect(
        store.cards.firstWhere((c) => c.id == card.id).isLost,
        isTrue,
      );
    });

    testWidgets('LinkCardScreen & CardsScreen render cleanly in Arabic RTL at 375x812',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      await store.orderPhysicalCard(deliveryAddress: 'Algiers, Algeria');

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: LinkCardScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LinkCardScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: CardsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CardsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
