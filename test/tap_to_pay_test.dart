import 'package:finease/core/theme/app_theme.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/cards/tap_to_pay_screen.dart';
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

  group('Step 13 — Tap to Pay Simulated (Feature D)', () {
    test('enforces per-tap limit, configurable PIN threshold, card contactless toggle, and auto-refund',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      await store.updateTapToPayLimits(
        perTapLimitCentimes: 500000, // 5,000 DZD
        pinRequiredAboveCentimes: 200000, // 2,000 DZD
      );
      expect(store.tapToPayLimitCentimes, 500000);
      expect(store.tapToPayPinThresholdCentimes, 200000);
      expect(store.tapRequiresPin(150000), isFalse);
      expect(store.tapRequiresPin(250000), isTrue);

      final card = store.cards.first;
      final startDzd = store.balancesCentimes['DZD']!;

      // Above per-tap limit -> declined without touching balance
      final overLimit = await store.executeSimulatedTapToPay(
        cardId: card.id,
        terminalName: 'POS Algiers',
        amountCentimes: 600000,
        pinOrBiometricVerified: true,
      );
      expect(overLimit.auth.approved, isFalse);
      expect(overLimit.auth.declineReason, 'exceeds_per_tap_limit');
      expect(store.balancesCentimes['DZD'], startDzd);

      // Above PIN threshold without PIN -> declined
      final noPin = await store.executeSimulatedTapToPay(
        cardId: card.id,
        terminalName: 'POS Algiers',
        amountCentimes: 250000,
        pinOrBiometricVerified: false,
      );
      expect(noPin.auth.approved, isFalse);
      expect(noPin.auth.declineReason, 'pin_required');
      expect(store.balancesCentimes['DZD'], startDzd);

      // Above PIN threshold WITH PIN -> approved & debited atomically
      final ok = await store.executeSimulatedTapToPay(
        cardId: card.id,
        terminalName: 'POS Algiers',
        amountCentimes: 250000,
        pinOrBiometricVerified: true,
        idempotencyKey: 'tap_ok_1',
      );
      expect(ok.auth.approved, isTrue);
      expect(ok.ledger.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd - 250000);

      // Simulated terminal decline -> auto-refunded
      final beforeDecline = store.balancesCentimes['DZD']!;
      final declined = await store.executeSimulatedTapToPay(
        cardId: card.id,
        terminalName: 'POS Algiers',
        amountCentimes: 100000,
        pinOrBiometricVerified: true,
        simulateFailure: true,
      );
      expect(declined.auth.approved, isFalse);
      expect(declined.ledger.refunded, isTrue);
      expect(store.balancesCentimes['DZD'], beforeDecline);

      // Contactless disabled -> declined
      await store.updateCardSettings(card.id, contactless: false);
      final off = await store.executeSimulatedTapToPay(
        cardId: card.id,
        terminalName: 'POS Algiers',
        amountCentimes: 100000,
        pinOrBiometricVerified: true,
      );
      expect(off.auth.declineReason, 'contactless_disabled');
    });

    testWidgets('TapToPayScreen renders cleanly in Arabic RTL at 375x812',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: TapToPayScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TapToPayScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
