import 'package:finease/core/config/subscriptions_config.dart';
import 'package:finease/core/theme/app_theme.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/subscriptions/subscriptions_screen.dart';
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

  group('Step 11 — Online Subscriptions (Feature B)', () {
    test('loads catalog config covering streaming, music, games, cloud, software',
        () async {
      final cfg = await SubscriptionsCatalogConfig.load();
      final cats = cfg.services.map((s) => s.category).toSet();
      expect(
        cats,
        containsAll({'streaming', 'music', 'games', 'cloud', 'software'}),
      );
      for (final svc in cfg.services) {
        expect(svc.plans, isNotEmpty);
        for (final p in svc.plans) {
          expect(p.priceDzdCentimes, greaterThan(0));
        }
      }
    });

    test('subscribes, fires 3-day reminder once, pauses/resumes/cancels, and changes card',
        () async {
      final now = DateTime(2027, 1, 2, 10, 0);
      final store = AppStore(
        secrets: InMemorySecretStorage(),
        now: () => now,
      );
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;
      final subRes = await store.subscribeToPlan(
        serviceId: 'sub_music_flow',
        serviceName: 'SoundWave Music (Demo)',
        category: 'music',
        planName: 'Individual Monthly',
        amountCentimes: 75000, // 750 DZD
        cycle: SubscriptionCycle.monthly,
        paymentSourceLabel: 'Finease Wallet (DZD)',
        firstNextBillingDate: now.add(const Duration(days: 2)),
      );
      expect(subRes.ledger.success, isTrue);
      expect(subRes.subscription, isNotNull);
      expect(store.balancesCentimes['DZD'], startDzd - 75000);

      // 3-day reminder fires once and never duplicates for the same cycle
      final sent1 = await store.checkSubscriptionReminders();
      expect(sent1, 1);
      final sent2 = await store.checkSubscriptionReminders();
      expect(sent2, 0);

      final subId = subRes.subscription!.id;
      await store.changeSubscriptionPaymentSource(
        subId,
        paymentCardId: store.cards.first.id,
        paymentSourceLabel: 'Finease Virtual •••• ${store.cards.first.safeLast4}',
      );
      expect(
        store.subscriptions.first.paymentCardId,
        store.cards.first.id,
      );

      await store.pauseSubscription(subId);
      expect(store.subscriptions.first.status, SubscriptionStatus.paused);

      await store.resumeSubscription(subId);
      expect(store.subscriptions.first.status, SubscriptionStatus.active);

      await store.cancelSubscription(subId);
      expect(store.subscriptions.first.status, SubscriptionStatus.cancelled);
    });

    test('failed renewal notifies, retries ONCE, and never double charges',
        () async {
      final now = DateTime(2027, 1, 2, 10, 0);
      final store = AppStore(
        secrets: InMemorySecretStorage(),
        now: () => now,
      );
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final subRes = await store.subscribeToPlan(
        serviceId: 'sub_cloud_vault',
        serviceName: 'CloudVault Storage (Demo)',
        category: 'cloud',
        planName: '200 GB Monthly',
        amountCentimes: 49000, // 490 DZD
        cycle: SubscriptionCycle.monthly,
        paymentSourceLabel: 'Finease Wallet (DZD)',
      );
      final subId = subRes.subscription!.id;
      final afterFirstDzd = store.balancesCentimes['DZD']!;

      // First attempt fails -> notifies & retries once -> succeeds, charged ONCE
      final retryOk = await store.processSubscriptionRenewal(
        subId,
        simulateFirstFailure: true,
        simulateRetryFailure: false,
      );
      expect(retryOk.charged, isTrue);
      expect(retryOk.retried, isTrue);
      expect(store.balancesCentimes['DZD'], afterFirstDzd - 49000);
      expect(
        store.notifications.any((n) => n.title.contains('retrying once')),
        isTrue,
      );

      // Both attempts fail -> zero net debit, marked paymentFailed
      final beforeBothFail = store.balancesCentimes['DZD']!;
      final retryFail = await store.processSubscriptionRenewal(
        subId,
        simulateFirstFailure: true,
        simulateRetryFailure: true,
      );
      expect(retryFail.charged, isFalse);
      expect(retryFail.retried, isTrue);
      expect(store.balancesCentimes['DZD'], beforeBothFail);
      expect(
        store.subscriptions.first.status,
        SubscriptionStatus.paymentFailed,
      );
    });

    testWidgets('SubscriptionsScreen renders cleanly in Arabic RTL at 375x812',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();
      await store.subscribeToPlan(
        serviceId: 'sub_stream_plus',
        serviceName: 'StreamBox HD (Demo)',
        category: 'streaming',
        planName: 'Standard Monthly',
        amountCentimes: 145000,
        cycle: SubscriptionCycle.monthly,
        paymentSourceLabel: 'Finease Wallet (DZD)',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildAppTheme(),
            locale: const Locale('ar'),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: SubscriptionsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SubscriptionsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
