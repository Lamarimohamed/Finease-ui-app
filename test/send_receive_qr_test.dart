import 'package:finease/data/app_store.dart';
import 'package:finease/features/qr/receive_qr_screen.dart';
import 'package:finease/features/transfer/transfer_form_screen.dart';
import 'package:finease/services/secret_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('QR payload codec, P2P lookup & incoming notification', () {
    test('FineaseQrPayload encodes & decodes static and dynamic P2P QRs cleanly', () {
      const staticQr = FineaseQrPayload(
        kind: 'p2p',
        identifier: '167894264852',
        displayName: 'John Doe',
        phone: '+213555234567',
      );
      final encodedStatic = staticQr.encode();
      final decodedStatic = FineaseQrPayload.tryParse(encodedStatic);
      expect(decodedStatic, isNotNull);
      expect(decodedStatic!.isDynamic, isFalse);
      expect(decodedStatic.displayName, 'John Doe');
      expect(decodedStatic.identifier, '167894264852');

      const dynamicQr = FineaseQrPayload(
        kind: 'p2p',
        identifier: '167894264852',
        displayName: 'John Doe',
        amountCentimes: 350000,
        currency: 'DZD',
      );
      final decodedDyn = FineaseQrPayload.tryParse(dynamicQr.encode());
      expect(decodedDyn, isNotNull);
      expect(decodedDyn!.isDynamic, isTrue);
      expect(decodedDyn.amountCentimes, 350000);
      expect(decodedDyn.currency, 'DZD');

      expect(FineaseQrPayload.tryParse('https://example.com'), isNull);
    });

    test('lookupRecipient resolves phone, account, contact, and QR before confirm',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      // Lookup by Algerian local phone
      final byPhone = await store.lookupRecipient('0661 10 20 30');
      expect(byPhone, isNotNull);
      expect(byPhone!.fullName, 'Yasmine Mansouri');

      // Lookup by saved contact account number
      final byContact = await store.lookupRecipient('851593578426');
      expect(byContact, isNotNull);
      expect(byContact!.fullName, 'Kristin Watson');

      // Lookup by QR payload with requested amount
      final qrStr = const FineaseQrPayload(
        kind: 'p2p',
        identifier: '160011223344',
        displayName: 'Amine Boudiaf',
        amountCentimes: 120000,
        currency: 'DZD',
      ).encode();
      final byQr = await store.lookupRecipient(qrStr);
      expect(byQr, isNotNull);
      expect(byQr!.fullName, 'Amine Boudiaf');
      expect(byQr.requestedAmountCentimes, 120000);

      // Unknown query returns null
      expect(await store.lookupRecipient('000000000000'), isNull);
    });

    test('receiveDemoTransfer credits atomically and notifies with sender name & amount',
        () async {
      final store = AppStore(secrets: InMemorySecretStorage());
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      final startDzd = store.balancesCentimes['DZD']!;
      final res = await store.receiveDemoTransfer(
        senderName: 'Karim Haddad',
        amountCentimes: 500000, // 5,000.00 DZD
        currency: 'DZD',
        idempotencyKey: 'idem_recv_1',
      );
      expect(res.success, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd + 500000);

      // Notification shows sender name and formatted amount
      final notif = store.notifications.first;
      expect(notif.title, contains('Karim Haddad'));
      expect(notif.body, contains('Karim Haddad'));
      expect(notif.body, contains('5,000.00'));

      // Duplicate key does not double-credit
      final dup = await store.receiveDemoTransfer(
        senderName: 'Karim Haddad',
        amountCentimes: 500000,
        currency: 'DZD',
        idempotencyKey: 'idem_recv_1',
      );
      expect(dup.wasDuplicate, isTrue);
      expect(store.balancesCentimes['DZD'], startDzd + 500000);
    });
  });

  group('Send & Receive QR UI (EN & Arabic RTL at 375x812)', () {
    testWidgets('TransferFormScreen shows verified full name BEFORE confirming',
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
          child: const MaterialApp(home: TransferFormScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Enter phone number and verify recipient before confirming
      await tester.enterText(find.byType(TextField).first, '0661 10 20 30');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verify recipient'));
      await tester.pumpAndSettle();

      expect(find.text('Verified recipient'), findsOneWidget);
      expect(find.text('Yasmine Mansouri'), findsOneWidget);
    });

    testWidgets('ReceiveQrScreen displays QrImageView and user name under QR in Arabic RTL',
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
            home: ReceiveQrScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('John Doe'), findsOneWidget);
      expect(find.text('استلام الأموال (QR)'), findsOneWidget);
    });
  });
}
