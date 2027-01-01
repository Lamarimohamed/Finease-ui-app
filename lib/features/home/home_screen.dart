import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../cards/order_physical_card_screen.dart';
import '../exchange/exchange_screen.dart';
import '../topup/topup_screen.dart';
import '../transfer/transfer_form_screen.dart';

/// Home screen faithfully implementing Figma `Home screen 1` (`250:14860`)
/// and `Home screen after transaction` (`151:6371`).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _convertFromCtrl = TextEditingController();
  final _convertToCtrl = TextEditingController();

  @override
  void dispose() {
    _convertFromCtrl.dispose();
    _convertToCtrl.dispose();
    super.dispose();
  }

  void _onConvertFromChanged(String raw) {
    final centimes = Money.parseToCentimes(raw);
    if (centimes == null || centimes <= 0) {
      _convertToCtrl.clear();
      return;
    }
    final converted = Money.convertCentimes(
      amountCentimes: centimes,
      fromCode: 'USD',
      toCode: 'EUR',
    );
    _convertToCtrl.text = Money.formatEditable(converted);
  }

  String _formatBalance(int centimes, Currency currency) =>
      Money.format(centimes, currency, compactWhole: true);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final currency = store.currencyObj;
    final txs = store.currentCurrencyTransactions;
    final primaryCard = store.cards.isNotEmpty ? store.cards.first : null;
    final hasPhysical = store.cards.any((c) => c.kind == CardKind.physical);
    final isAr = context.isArabic;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Sticky Top Navbar (Avatar, Search, Notifications)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => store.setTab(4),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.stroke),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/figma/common/avatar.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => _showSearchSheet(context, store),
                          icon: SvgPicture.asset(
                            'assets/figma/common/ic_search.svg',
                            width: 24,
                            height: 24,
                          ),
                        ),
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            IconButton(
                              onPressed: () =>
                                  _showNotificationsSheet(context, store),
                              icon: SvgPicture.asset(
                                'assets/figma/common/ic_notification.svg',
                                width: 24,
                                height: 24,
                              ),
                            ),
                            if (store.unreadNotificationCount > 0)
                              Positioned(
                                right: 10,
                                top: 10,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Balance Header & Currency Selector
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => _showCurrencyPicker(context, store),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CurrencyFlag(currency: currency),
                            const SizedBox(width: 6),
                            Text(
                              currency.localizedName(isAr),
                              style: AppText.subheading,
                            ),
                            const SizedBox(width: 8),
                            SvgPicture.asset(
                              'assets/figma/common/ic_chevron_down_bold.svg',
                              width: 14,
                              height: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _formatBalance(store.currentBalanceCentimes, currency),
                      style: AppText.display,
                    ),
                    const SizedBox(height: 6),
                    Text(context.tr('balance'),
                        style: AppText.subheadingSemibold),
                    const SizedBox(height: 22),

                    // Small Actions Row: Add, Transfer, Send, Exchange
                    Row(
                      children: [
                        Expanded(
                          child: _QuickAction(
                            label: context.tr('action_add'),
                            filled: true,
                            icon: SvgPicture.asset(
                              'assets/figma/common/ic_plus_white.svg',
                              width: 24,
                              height: 24,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const TopUpScreen(),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: _QuickAction(
                            label: context.tr('action_transfer'),
                            icon: SvgPicture.asset(
                              'assets/figma/common/ic_send_plane.svg',
                              width: 24,
                              height: 24,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const TransferFormScreen(),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: _QuickAction(
                            label: context.tr('action_send'),
                            icon: Transform.rotate(
                              angle: 1.5708, // 90 deg -> points up like Figma
                              child: SvgPicture.asset(
                                'assets/figma/common/ic_back_arrow.svg',
                                width: 16,
                                height: 14,
                                colorFilter: const ColorFilter.mode(
                                  AppColors.primary,
                                  BlendMode.srcIn,
                                ),
                              ),
                            ),
                            onTap: () => store.setTab(2),
                          ),
                        ),
                        Expanded(
                          child: _QuickAction(
                            label: context.tr('action_exchange'),
                            icon: SvgPicture.asset(
                              'assets/figma/common/ic_exchange.svg',
                              width: 24,
                              height: 24,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ExchangeScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Transactions Section
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(context.tr('transactions'),
                            style: AppText.footnoteSemibold),
                        if (txs.isNotEmpty)
                          GestureDetector(
                            onTap: () => _showAllTransactionsSheet(
                              context,
                              store.allTransactionsSorted,
                            ),
                            child: Text(
                              context.tr('see_all'),
                              style: AppText.footnoteSemibold.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (txs.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Row(
                          children: [
                            SvgPicture.asset(
                              'assets/figma/common/ic_info.svg',
                              width: 24,
                              height: 24,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                context.tr('no_transactions'),
                                style: AppText.footnoteMedium,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Column(
                          children: txs.take(4).toList().asMap().entries.map((e) {
                            final isLast = e.key == (txs.length < 4 ? txs.length - 1 : 3);
                            return Column(
                              children: [
                                TransactionTile(
                                  tx: e.value,
                                  onTap: () =>
                                      showTransactionDetailSheet(context, e.value),
                                ),
                                if (!isLast) const Divider(indent: 58, endIndent: 12),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // My cards promo card (matches Figma exactly)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.stroke),
                  ),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: () => store.setTab(1),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(context.tr('my_cards'),
                                      style: AppText.subheadingSemibold),
                                  const SizedBox(height: 4),
                                  Text(
                                    hasPhysical
                                        ? '${store.cards.length} ${context.tr('cards')}'
                                        : context.tr('virtual_card_ready'),
                                    style: AppText.footnote,
                                  ),
                                ],
                              ),
                            ),
                            if (primaryCard != null)
                              FinEaseCardWidget(card: primaryCard, mini: true),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(),
                      ),
                      PrimaryButton(
                        height: 38,
                        label: hasPhysical
                            ? context.tr('manage_cards')
                            : context.tr('add_physical_card'),
                        leading: hasPhysical
                            ? null
                            : SvgPicture.asset(
                                'assets/figma/common/ic_plus_white.svg',
                                width: 18,
                                height: 18,
                              ),
                        onPressed: () {
                          if (hasPhysical) {
                            store.setTab(1);
                          } else {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const OrderPhysicalCardScreen(),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // Automate Your Savings card (matches Figma exactly)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.stroke),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('automate_savings'),
                          style: AppText.subheadingSemibold),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('automate_savings_sub'),
                        style: AppText.footnote,
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AspectRatio(
                          aspectRatio: 311 / 195,
                          child: Image.asset(
                            'assets/figma/home/banner_savings.jpg',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (store.scheduledDeposits.isEmpty)
                        Row(
                          children: [
                            SvgPicture.asset(
                              'assets/figma/common/ic_info.svg',
                              width: 22,
                              height: 22,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.tr('no_schedule_yet'),
                                style: AppText.footnoteMedium,
                              ),
                            ),
                          ],
                        )
                      else
                        Column(
                          children: store.scheduledDeposits.map((d) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  const Icon(Icons.savings_outlined,
                                      size: 20, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${d.goalName} • ${Money.format(d.amountCentimes, Currency.byCode(d.currency), compactWhole: true)} ${d.frequency}',
                                      style: AppText.footnoteSemibold,
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: d.active,
                                    activeThumbColor: AppColors.primary,
                                    onChanged: (_) =>
                                        store.toggleScheduledDeposit(d.id),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(),
                      ),
                      PrimaryButton(
                        height: 38,
                        label: store.scheduledDeposits.isEmpty
                            ? context.tr('schedule_now')
                            : context.tr('add_schedule'),
                        onPressed: () =>
                            _showScheduleDepositSheet(context, store),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // Invite friends banner (matches Figma)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GestureDetector(
                  onTap: () => _showInviteSheet(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: SvgPicture.asset(
                            'assets/figma/common/ic_gift.svg',
                            width: 22,
                            height: 22,
                            colorFilter: const ColorFilter.mode(
                              AppColors.primary,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.tr('invite_title'),
                                  style: AppText.heading),
                              const SizedBox(height: 2),
                              Text(
                                context.tr('invite_sub'),
                                style: AppText.footnoteMedium,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: AppColors.heading),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            // Convert money widget (matches Figma)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('convert_money'),
                        style: AppText.footnoteSemibold),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        height: 205,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/figma/home/banner_convert.jpg',
                              fit: BoxFit.cover,
                            ),
                            Container(color: const Color(0x33000000)),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: ClipRect(
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14,
                                    ),
                                    color: const Color(0xB3FFFFFF),
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          const TextSpan(
                                            text: '1 USD = 0.85 EUR ',
                                            style: AppText.heading,
                                          ),
                                          TextSpan(
                                            text: '| ',
                                            style: AppText.heading.copyWith(
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                          TextSpan(
                                            text: context.tr('updated_just_now'),
                                            style: AppText.footnoteMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FinEaseInput(
                      label: context.tr('amount_in_usd'),
                      hint: '100.00',
                      controller: _convertFromCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      prefix: const CurrencyFlag(currency: Currency.usd),
                      onChanged: _onConvertFromChanged,
                    ),
                    const SizedBox(height: 8),
                    FinEaseInput(
                      label: context.tr('amount_in_eur'),
                      hint: '85.00',
                      controller: _convertToCtrl,
                      readOnly: true,
                      prefix: const CurrencyFlag(currency: Currency.eur),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      height: 42,
                      label: context.tr('convert'),
                      onPressed: () {
                        final initialCentimes =
                            Money.parseToCentimes(_convertFromCtrl.text) ??
                                10000;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ExchangeScreen(
                              initialFrom: 'USD',
                              initialTo: 'EUR',
                              initialAmountCentimes: initialCentimes,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCurrencyPicker(BuildContext context, AppStore store) {
    final isAr = context.isArabic;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.stroke,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(context.tr('select_currency'), style: AppText.heading),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: Currency.all.map((c) {
                      final bal = store.balancesCentimes[c.code] ?? 0;
                      final selected = c.code == store.selectedCurrency;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                        leading: CurrencyFlag(currency: c, width: 28, height: 21),
                        title: Text('${c.localizedName(isAr)} (${c.code})',
                            style: AppText.subheadingSemibold),
                        subtitle: Text(
                          '${context.tr('balance')}: ${_formatBalance(bal, c)}',
                          style: AppText.footnote,
                        ),
                        trailing: selected
                            ? const Icon(Icons.check_circle,
                                color: AppColors.primary)
                            : null,
                        onTap: () {
                          store.selectCurrency(c.code);
                          Navigator.of(ctx).pop();
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showScheduleDepositSheet(BuildContext context, AppStore store) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ScheduleDepositSheet(store: store),
    );
  }

  void _showInviteSheet(BuildContext context) {
    const code = 'FINEASE-JOHN5';
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.card_giftcard_rounded,
                    color: AppColors.primary, size: 28),
              ),
              const SizedBox(height: 14),
              const Text('Invite friends & earn \$5', style: AppText.title2),
              const SizedBox(height: 6),
              const Text(
                'Share your personal code. When a friend opens a FinEase account and tops up, you both receive \$5.',
                style: AppText.footnote,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(code, style: AppText.heading),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(const ClipboardData(text: code));
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Referral code copied to clipboard')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationsSheet(BuildContext context, AppStore store) {
    store.markAllNotificationsRead();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.stroke,
                borderRadius: BorderRadius.circular(100),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Notifications', style: AppText.title2),
              ),
            ),
            Expanded(
              child: store.notifications.isEmpty
                  ? const Center(
                      child: Text('No notifications yet', style: AppText.footnote),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: store.notifications.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (_, i) {
                        final n = store.notifications[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.notifications_none_rounded,
                                color: AppColors.primary, size: 20),
                          ),
                          title: Text(n.title, style: AppText.subheadingSemibold),
                          subtitle: Text(n.body, style: AppText.footnote),
                          trailing: Text(
                            DateFormat('MMM d').format(n.date),
                            style: AppText.caption1,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSearchSheet(BuildContext context, AppStore store) {
    String query = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = store.allTransactionsSorted.where((t) {
            if (query.trim().isEmpty) return true;
            final q = query.toLowerCase();
            return t.title.toLowerCase().contains(q) ||
                t.subtitle.toLowerCase().contains(q) ||
                t.currency.toLowerCase().contains(q);
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                children: [
                  FinEaseInput(
                    label: 'Search transactions',
                    hint: 'Merchant, contact, currency...',
                    prefix: const Icon(Icons.search, size: 20),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matching transactions',
                                style: AppText.footnote),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const Divider(),
                            itemBuilder: (_, i) => TransactionTile(
                              tx: filtered[i],
                              onTap: () => showTransactionDetailSheet(
                                context,
                                filtered[i],
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAllTransactionsSheet(
    BuildContext context,
    List<AppTransaction> txs,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('All transactions', style: AppText.title2),
              ),
            ),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: txs.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) => TransactionTile(
                  tx: txs[i],
                  onTap: () => showTransactionDetailSheet(context, txs[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final bool filled;

  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? AppColors.primary : Colors.transparent,
              border: filled ? null : Border.all(color: AppColors.primary),
            ),
            alignment: Alignment.center,
            child: icon,
          ),
          const SizedBox(height: 8),
          Text(label, style: AppText.footnoteSemibold),
        ],
      ),
    );
  }
}

/// Reusable transaction row used on Home, Cards, and Transfer screens.
class TransactionTile extends StatelessWidget {
  final AppTransaction tx;
  final VoidCallback? onTap;

  const TransactionTile({super.key, required this.tx, this.onTap});

  IconData get _icon {
    switch (tx.type) {
      case TxType.topUp:
        return Icons.add_circle_outline_rounded;
      case TxType.transferOut:
        return Icons.north_east_rounded;
      case TxType.transferIn:
        return Icons.south_west_rounded;
      case TxType.exchange:
        return Icons.currency_exchange_rounded;
      case TxType.cardPayment:
        return Icons.credit_card_rounded;
      case TxType.refund:
        return Icons.replay_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = Currency.byCode(tx.currency);
    final formatted = Money.format(tx.amountCentimes, cur, signed: true);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tx.isIncome
                    ? AppColors.primaryLight
                    : AppColors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _icon,
                size: 20,
                color: tx.isIncome ? AppColors.primary : AppColors.heading,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tx.title, style: AppText.subheadingSemibold),
                  const SizedBox(height: 2),
                  Text(
                    '${tx.subtitle} • ${DateFormat('EEE, MMM d').format(tx.date)}',
                    style: AppText.caption1.copyWith(fontWeight: FontWeight.w400),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatted,
              style: AppText.subheadingSemibold.copyWith(
                fontFamily: 'Satoshi',
                color: tx.isIncome ? AppColors.primary : AppColors.heading,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showTransactionDetailSheet(BuildContext context, AppTransaction tx) {
  final cur = Currency.byCode(tx.currency);
  final formatted = Money.format(tx.amountCentimes, cur, signed: true);

  showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                formatted,
                style: AppText.display.copyWith(
                  color: tx.isIncome ? AppColors.primary : AppColors.heading,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(child: Text(tx.title, style: AppText.heading)),
            const SizedBox(height: 18),
            _DetailRow('Status', tx.status.toUpperCase()),
            _DetailRow('Type', tx.subtitle),
            _DetailRow('Category', tx.category.name),
            _DetailRow('Date', DateFormat('MMM d, yyyy • HH:mm').format(tx.date)),
            if (tx.note != null && tx.note!.isNotEmpty)
              _DetailRow('Note', tx.note!),
            _DetailRow('Reference', tx.id.substring(0, tx.id.length.clamp(0, 12))),
            const SizedBox(height: 14),
            PrimaryButton(
              label: context.tr('done'),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.footnote),
          Text(value, style: AppText.footnoteSemibold),
        ],
      ),
    );
  }
}

class _ScheduleDepositSheet extends StatefulWidget {
  final AppStore store;
  const _ScheduleDepositSheet({required this.store});

  @override
  State<_ScheduleDepositSheet> createState() => _ScheduleDepositSheetState();
}

class _ScheduleDepositSheetState extends State<_ScheduleDepositSheet> {
  final _amountCtrl = TextEditingController(text: '100');
  final _goalCtrl = TextEditingController(text: 'Emergency Fund');
  String _frequency = 'Monthly';

  @override
  void dispose() {
    _amountCtrl.dispose();
    _goalCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Schedule auto-savings', style: AppText.title2),
            const SizedBox(height: 6),
            const Text(
              'Automatically move funds to your savings goal on your schedule.',
              style: AppText.footnote,
            ),
            const SizedBox(height: 16),
            FinEaseInput(
              label: 'Goal name',
              controller: _goalCtrl,
            ),
            const SizedBox(height: 12),
            FinEaseInput(
              label: 'Amount (${widget.store.selectedCurrency})',
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            FinEaseSegmentedPicker(
              options: const ['Weekly', 'Bi-weekly', 'Monthly'],
              selectedIndex:
                  ['Weekly', 'Bi-weekly', 'Monthly'].indexOf(_frequency),
              onChanged: (i) => setState(
                () => _frequency = ['Weekly', 'Bi-weekly', 'Monthly'][i],
              ),
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Save schedule',
              onPressed: () {
                final centimes = Money.parseToCentimes(_amountCtrl.text) ?? 0;
                if (centimes <= 0) return;
                widget.store.addScheduledDeposit(
                  amountCentimes: centimes,
                  currency: widget.store.selectedCurrency,
                  frequency: _frequency,
                  dayOfMonth: 1,
                  goalName: _goalCtrl.text.trim().isEmpty
                      ? 'Savings'
                      : _goalCtrl.text.trim(),
                );
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Auto-savings scheduled!')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
