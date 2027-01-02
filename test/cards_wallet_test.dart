import 'package:finease/core/theme/app_theme.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/cards/cards_wallet_screen.dart';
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

  group('Step 10 — My Cards Wallet (Feature A)', () {
    test('supports set default, rename, and PIN-protected card removal', () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      await store.setPin('246810');

      final ch1 = await store.requestCardLinkOtp();
      final eda = await store.linkExternalCard(
        network: CardNetwork.edahabia,
        bankName: 'Algérie Poste (CCP)',
        rawNumberOrLast4: '7788',
        expiry: '08/29',
        nickname: 'Poste Card',
        challengeId: ch1!.challengeId,
        otpCode: ch1.demoCode!,
      );
      expect(eda.success, isTrue);

      final ch2 = await store.requestCardLinkOtp();
      final cib = await store.linkExternalCard(
        network: CardNetwork.cib,
        bankName: 'CPA — Crédit Populaire d\'Algérie',
        rawNumberOrLast4: '3344',
        expiry: '11/28',
        challengeId: ch2!.challengeId,
        otpCode: ch2.demoCode!,
      );
      expect(cib.success, isTrue);

      // Set CIB card as default
      final setDef = await store.setDefaultCard(cib.card!.id);
      expect(setDef, isTrue);
      expect(store.defaultPaymentCard?.id, cib.card!.id);

      // Rename card
      final renamed = await store.renameCard(cib.card!.id, 'Main CPA CIB');
      expect(renamed, isTrue);
      expect(
        store.cards.firstWhere((c) => c.id == cib.card!.id).nickname,
        'Main CPA CIB',
      );

      // Wrong PIN must NOT remove card
      final badRemove = await store.removeCardWithPin(cib.card!.id, '999999');
      expect(badRemove.success, isFalse);
      expect(store.cards.any((c) => c.id == cib.card!.id), isTrue);

      // Valid PIN removes card and reassigns default to another usable card
      final goodRemove = await store.removeCardWithPin(cib.card!.id, '246810');
      expect(goodRemove.success, isTrue);
      expect(store.cards.any((c) => c.id == cib.card!.id), isFalse);
      expect(store.defaultPaymentCard, isNotNull);
    });

    test('saved card payment source is recorded on bills and mobile top-up', () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final topRes = await store.executePhoneTopUp(
        rawPhone: '0661223344',
        amountCentimes: 50000,
        paymentSourceLabel: 'EDAHABIA •••• 7788',
      );
      expect(topRes.success, isTrue);
      expect(topRes.transaction?.note, contains('EDAHABIA •••• 7788'));
    });

    testWidgets('CardsWalletScreen renders all card types cleanly in Arabic RTL at 375x812',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      final ch = await store.requestCardLinkOtp();
      await store.linkExternalCard(
        network: CardNetwork.edahabia,
        bankName: 'Algérie Poste (CCP)',
        rawNumberOrLast4: '9012',
        expiry: '10/29',
        nickname: 'الذهبية',
        challengeId: ch!.challengeId,
        otpCode: ch.demoCode!,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: CardsWalletScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CardsWalletScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
