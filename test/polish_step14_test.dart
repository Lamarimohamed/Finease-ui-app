import 'package:finease/core/theme/app_theme.dart';
import 'package:finease/data/app_store.dart';
import 'package:finease/features/notifications/notifications_screen.dart';
import 'package:finease/features/profile/help_screen.dart';
import 'package:finease/features/transfer/beneficiaries_screen.dart';
import 'package:finease/features/transfer/transfer_overall_screen.dart';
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

  group('Step 14 — Beneficiaries, Notifications, Change PIN, Help & Structured Icon Hub',
      () {
    test('supports per-user beneficiaries CRUD, notification read/clear, and change 6-digit PIN',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      // Beneficiaries CRUD
      final added = await store.addContact(
        name: 'Amine Benali',
        accountNumber: '0661998877',
        bank: 'BEA',
      );
      expect(added, isNotNull);
      expect(store.contacts.any((c) => c.id == added!.id), isTrue);

      final edited = await store.updateContact(
        id: added!.id,
        name: 'Amine B.',
        accountNumber: '0661998800',
        bank: 'CPA',
      );
      expect(edited, isTrue);
      expect(
        store.contacts.firstWhere((c) => c.id == added.id).name,
        'Amine B.',
      );

      final deleted = await store.deleteContact(added.id);
      expect(deleted, isTrue);
      expect(store.contacts.any((c) => c.id == added.id), isFalse);

      // Notifications individual read + clear read
      final firstUnread = store.notifications.firstWhere((n) => !n.read);
      await store.markNotificationRead(firstUnread.id);
      expect(
        store.notifications.firstWhere((n) => n.id == firstUnread.id).read,
        isTrue,
      );
      await store.clearReadNotifications();
      expect(store.notifications.any((n) => n.read), isFalse);

      // Change 6-digit PIN (wrong current rejected, valid succeeds)
      final bad = await store.changePin(
        currentPin: '000000',
        newPin: '654321',
      );
      expect(bad.success, isFalse);

      final good = await store.changePin(
        currentPin: '123456',
        newPin: '654321',
      );
      expect(good.success, isTrue);
      expect(await store.verifyPin('654321'), isTrue);
      expect(await store.verifyPin('123456'), isFalse);
    });

    testWidgets(
        'TransferOverallScreen icon grid, Beneficiaries, Notifications & Help render cleanly in Arabic RTL at 375x812',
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
        TransferOverallScreen(),
        BeneficiariesScreen(),
        NotificationsScreen(),
        HelpScreen(),
      ]) {
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              theme: buildAppTheme(),
              locale: const Locale('ar'),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: screen,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Unexpected exception on ${screen.runtimeType}',
        );
      }
    });
  });
}
