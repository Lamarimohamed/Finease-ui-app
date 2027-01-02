import 'package:finease/data/app_store.dart';
import 'package:finease/data/models.dart';
import 'package:finease/features/home/home_screen.dart';
import 'package:finease/features/wallet/transaction_history_screen.dart';
import 'package:finease/features/wallet/transaction_receipt_sheet.dart';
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

  group('Balance visibility & transaction filtering', () {
    test('balanceHidden toggles and persists across AppStore reload', () async {
      final secrets = InMemorySecretStorage();
      final store = AppStore(secrets: secrets);
      addTearDown(store.dispose);
      await store.init();
      await store.loginAsDemo();

      expect(store.balanceHidden, isFalse);
      await store.toggleBalanceHidden();
      expect(store.balanceHidden, isTrue);

      final reloaded = AppStore(secrets: secrets);
      addTearDown(reloaded.dispose);
      await reloaded.init();
      expect(reloaded.balanceHidden, isTrue);

      await reloaded.toggleBalanceHidden();
      expect(reloaded.balanceHidden, isFalse);
    });

    test('TransactionFilter filters by search, direction, category, status, currency, and date',
        () {
      final now = DateTime(2027, 1, 15, 14, 0);
      final txs = [
        AppTransaction(
          id: 'tx_today_in',
          type: TxType.topUp,
          category: TxCategory.topUps,
          title: 'BaridiMob Deposit',
          subtitle: 'Demo RIP',
          amountCentimes: 250000,
          currency: 'DZD',
          date: DateTime(2027, 1, 15, 10, 30),
          note: 'Salary bonus',
          status: 'completed',
        ),
        AppTransaction(
          id: 'tx_5d_out',
          type: TxType.cardPayment,
          category: TxCategory.food,
          title: 'Cafe Casbah',
          subtitle: 'Virtual Card',
          amountCentimes: -1500,
          currency: 'USD',
          date: DateTime(2027, 1, 10, 9, 0),
          status: 'completed',
        ),
        AppTransaction(
          id: 'tx_20d_refund',
          type: TxType.refund,
          category: TxCategory.bills,
          title: 'Refund: Mobilis',
          subtitle: 'Automatic refund',
          amountCentimes: 100000,
          currency: 'DZD',
          date: DateTime(2026, 12, 26, 18, 0),
          status: 'refunded',
        ),
        AppTransaction(
          id: 'tx_60d_old',
          type: TxType.transferOut,
          category: TxCategory.transfers,
          title: 'Karim Haddad',
          subtitle: 'Standard transfer',
          amountCentimes: -50000,
          currency: 'EUR',
          date: DateTime(2026, 11, 15, 12, 0),
          status: 'completed',
        ),
      ];

      // Search by note & reference ID
      expect(
        const TransactionFilter(query: 'salary')
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_today_in'],
      );
      expect(
        const TransactionFilter(query: 'tx_20d_refund')
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_20d_refund'],
      );

      // Direction
      expect(
        const TransactionFilter(direction: TxDirectionFilter.incoming)
            .apply(txs, now: now)
            .length,
        2,
      );
      expect(
        const TransactionFilter(direction: TxDirectionFilter.outgoing)
            .apply(txs, now: now)
            .length,
        2,
      );

      // Category & status & currency
      expect(
        const TransactionFilter(category: TxCategory.food)
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_5d_out'],
      );
      expect(
        const TransactionFilter(status: 'refunded')
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_20d_refund'],
      );
      expect(
        const TransactionFilter(currency: 'DZD')
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_today_in', 'tx_20d_refund'],
      );

      // Date presets
      expect(
        const TransactionFilter(dateRange: TxDateRangeFilter.today)
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_today_in'],
      );
      expect(
        const TransactionFilter(dateRange: TxDateRangeFilter.last7Days)
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_today_in', 'tx_5d_out'],
      );
      expect(
        const TransactionFilter(dateRange: TxDateRangeFilter.last30Days)
            .apply(txs, now: now)
            .map((e) => e.id),
        ['tx_today_in', 'tx_5d_out', 'tx_20d_refund'],
      );
    });

    test('TransactionReceiptFormatter formats clean plain-text receipt with centimes',
        () {
      final tx = AppTransaction(
        id: 'tx_receipt_9988',
        type: TxType.transferOut,
        category: TxCategory.transfers,
        title: 'Yasmine Mansouri',
        subtitle: 'Standard transfer',
        amountCentimes: -12550,
        currency: 'USD',
        date: DateTime(2027, 1, 1, 14, 30),
        note: 'Rent split',
        status: 'completed',
      );

      final text = TransactionReceiptFormatter.formatPlainText(
        tx,
        isDemoLedger: true,
      );
      expect(text, contains('FinEase Receipt (Demo)'));
      expect(text, contains('Yasmine Mansouri'));
      expect(text, contains(r'-$125.50 (USD)'));
      expect(text, contains('COMPLETED'));
      expect(text, contains('Rent split'));
      expect(text, contains('tx_receipt_9988'));
    });
  });

  group('Wallet UI widgets (EN & Arabic RTL at 375x812)', () {
    testWidgets('HomeScreen eye toggle hides and reveals balance cleanly',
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
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Initially visible ($2,450)
      expect(find.text(r'$2,450'), findsOneWidget);
      expect(find.text('••••••'), findsNothing);

      // Tap hide toggle -> masked
      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pumpAndSettle();
      expect(find.text('••••••'), findsOneWidget);
      expect(find.text(r'$2,450'), findsNothing);

      // Tap show toggle -> revealed
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
      expect(find.text(r'$2,450'), findsOneWidget);
    });

    testWidgets(
        'TransactionHistoryScreen filters and opens formatted receipt in Arabic RTL at 375x812',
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
            home: TransactionHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Filter by Incoming in Arabic RTL
      await tester.tap(find.text('الواردة'));
      await tester.pumpAndSettle();
      expect(find.text('Card Top Up'), findsOneWidget);
      expect(find.text('Blue Bottle Coffee'), findsNothing);

      // Open formatted receipt sheet
      await tester.tap(find.text('Card Top Up'));
      await tester.pumpAndSettle();
      expect(find.text('إيصال المعاملة'), findsOneWidget);
      expect(find.text('نسخ الإيصال'), findsOneWidget);
    });
  });
}
