import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../home/home_screen.dart';
import 'cards_wallet_screen.dart';
import 'link_card_screen.dart';
import 'order_physical_card_screen.dart';
import 'tap_to_pay_screen.dart';

/// Cards hub faithfully implementing Figma:
/// - Virtual card screen (`162:11176`)
/// - Frozen virtual card (`173:6536`)
/// - Limit bottom sheet (`173:6798`)
/// - Card details behind PIN (`174:7902` / `174:9835`)
/// - Physical card tab (`172:6200`)
/// - Card management (`177:10173`)
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  late final PageController _pageController;
  int _segment = 0; // 0: Virtual card, 1: Physical card
  int _cardIndex = 0;
  final Set<String> _revealedCardIds = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.9);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _switchSegment(int segment) {
    setState(() {
      _segment = segment;
      _cardIndex = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cur = store.currencyObj;
    final kind = _segment == 0 ? CardKind.virtual : CardKind.physical;
    final filtered = store.cards.where((c) => c.kind == kind).toList();
    if (_cardIndex >= filtered.length) _cardIndex = 0;
    final activeCard = filtered.isNotEmpty ? filtered[_cardIndex] : null;
    final cardTxs = store.allTransactionsSorted
        .where((t) =>
            t.type == TxType.cardPayment || t.type == TxType.transferOut)
        .take(5)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(context.tr('cards'), style: AppText.largeTitle),
                    TextButton.icon(
                      onPressed: () async {
                        if (_segment == 0) {
                          await store.createVirtualCard();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('New virtual card created!'),
                            ),
                          );
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const OrderPhysicalCardScreen(),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.add,
                          size: 18, color: AppColors.primary),
                      label: Text(
                        context.tr('add'),
                        style: AppText.footnoteSemibold.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Segmented Picker: Virtual card / Physical card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: FinEaseSegmentedPicker(
                  options: [
                    context.tr('virtual_card'),
                    context.tr('physical_card'),
                  ],
                  selectedIndex: _segment,
                  onChanged: _switchSegment,
                ),
              ),
            ),

            if (activeCard == null)
              SliverToBoxAdapter(
                child: _PhysicalCardPromo(
                  onOrder: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const OrderPhysicalCardScreen(),
                    ),
                  ),
                ),
              )
            else ...[
              // Available to spend
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                  child: Column(
                    children: [
                      Text(
                        Money.format(
                          store.currentBalanceCentimes,
                          cur,
                          compactWhole: true,
                        ),
                        style: AppText.display,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr('available_to_spend'),
                        style: AppText.footnoteMedium,
                      ),
                    ],
                  ),
                ),
              ),

              // Card Carousel
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 205,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: filtered.length,
                    onPageChanged: (i) => setState(() => _cardIndex = i),
                    itemBuilder: (_, i) {
                      final card = filtered[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FinEaseCardWidget(
                          card: card,
                          revealDetails: _revealedCardIds.contains(card.id),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Stepper dots
              if (filtered.length > 1)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(filtered.length, (i) {
                        final active = i == _cardIndex;
                        return Container(
                          width: active ? 24 : 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primary
                                : AppColors.primary.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(100),
                          ),
                        );
                      }),
                    ),
                  ),
                ),

              // 4 Card Quick Actions: Limit, Freeze, Show details, Settings
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: _CardActionButton(
                          icon: Icons.speed_rounded,
                          label: context.tr('limit'),
                          onTap: () => _showLimitSheet(context, store, activeCard),
                        ),
                      ),
                      Expanded(
                        child: _CardActionButton(
                          icon: activeCard.isFrozen
                              ? Icons.lock_open_rounded
                              : Icons.ac_unit_rounded,
                          label: activeCard.isFrozen
                              ? context.tr('unfreeze')
                              : context.tr('freeze'),
                          highlighted: activeCard.isFrozen,
                          onTap: () => store.toggleFreezeCard(activeCard.id),
                        ),
                      ),
                      Expanded(
                        child: _CardActionButton(
                          icon: _revealedCardIds.contains(activeCard.id)
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          label: context.tr('show_details'),
                          onTap: () => _toggleRevealDetails(store, activeCard),
                        ),
                      ),
                      Expanded(
                        child: _CardActionButton(
                          icon: Icons.tune_rounded,
                          label: context.tr('settings'),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  CardManagementScreen(cardId: activeCard.id),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Spending limit progress bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                context.tr('monthly_limit'),
                                style: AppText.footnoteSemibold,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${Money.format(activeCard.spentThisMonthCentimes, Currency.usd, compactWhole: true)} / ${Money.format(activeCard.monthlyLimitCentimes, Currency.usd, compactWhole: true)}',
                                style: AppText.footnoteSemibold.copyWith(
                                  color: AppColors.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(100),
                          child: LinearProgressIndicator(
                            value: activeCard.monthlyLimitCentimes > 0
                                ? (activeCard.spentThisMonthCentimes /
                                        activeCard.monthlyLimitCentimes)
                                    .clamp(0.0, 1.0)
                                : 0.0,
                            minHeight: 6,
                            backgroundColor: AppColors.stroke,
                            valueColor:
                                const AlwaysStoppedAnimation(AppColors.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Physical card delivery tracking stepper (when ordered)
              if (activeCard.kind == CardKind.physical &&
                  activeCard.orderStatus != CardOrderStatus.none)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                    child: _OrderStatusTrackerCard(
                      card: activeCard,
                      onAdvance: () =>
                          store.advancePhysicalCardOrderStatus(activeCard.id),
                    ),
                  ),
                ),

              // Structured Card Services panel (real icons, FinEase card surface)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('card_services_section'),
                        style: AppText.footnoteSemibold,
                      ),
                      const SizedBox(height: 8),
                      Material(
                        color: AppColors.white,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: AppColors.stroke),
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.wallet_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                context.tr('cards_wallet_title'),
                                style: AppText.subheadingSemibold,
                              ),
                              subtitle: Text(
                                '${store.cards.length} • ${context.tr('cards_wallet_sub')}',
                                style: AppText.caption1,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const CardsWalletScreen(),
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.add_card_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                context.tr('card_link_title'),
                                style: AppText.subheadingSemibold,
                              ),
                              subtitle: Text(
                                store.linkedCards.isEmpty
                                    ? context.tr('card_link_sub')
                                    : '${store.linkedCards.length} • ${context.tr('card_link_sub')}',
                                style: AppText.caption1,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const LinkCardScreen(),
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.contactless_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                context.tr('tap_title'),
                                style: AppText.subheadingSemibold,
                              ),
                              subtitle: Text(
                                context.tr('tap_entry_sub'),
                                style: AppText.caption1,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const TapToPayScreen(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Card Transactions
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Transactions', style: AppText.footnoteSemibold),
                      const SizedBox(height: 8),
                      if (cardTxs.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.stroke),
                          ),
                          child: const Text(
                            'No card transactions yet.',
                            style: AppText.footnote,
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
                            children: cardTxs.asMap().entries.map((e) {
                              final isLast = e.key == cardTxs.length - 1;
                              return Column(
                                children: [
                                  TransactionTile(
                                    tx: e.value,
                                    onTap: () => showTransactionDetailSheet(
                                        context, e.value),
                                  ),
                                  if (!isLast)
                                    const Divider(indent: 58, endIndent: 12),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _toggleRevealDetails(AppStore store, PaymentCard card) async {
    if (_revealedCardIds.contains(card.id)) {
      setState(() => _revealedCardIds.remove(card.id));
      return;
    }
    final ok = await showPasscodeVerificationSheet(
      context,
      onVerifyDetailed: store.verifyPinDetailed,
      onSetNewPin: store.setPin,
      requiresPinReset: store.requiresPinReset,
      isLocked: store.isPinLocked,
      lockRemaining: store.pinLockRemaining,
      biometricsAvailable: store.biometricsEnabled,
      onBiometricUnlock: () => store.authenticateWithBiometrics(
        reason: context.tr('biometric_reason'),
      ),
      title: context.tr('card_details'),
    );
    if (!ok || !mounted) return;
    setState(() => _revealedCardIds.add(card.id));
    _showCardDetailsSheet(context, card);
  }

  void _showCardDetailsSheet(BuildContext context, PaymentCard card) {
    final tokenSuffix = card.token.length > 8
        ? '••••${card.token.substring(card.token.length - 6)}'
        : card.token;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('card_details'), style: AppText.title2),
              const SizedBox(height: 16),
              _CopyableDetail('Cardholder', card.holder),
              _CopyableDetail('Card number', card.maskedNumber),
              _CopyableDetail('Expiry date', card.expiry),
              _CopyableDetail(context.tr('card_token_ref'), tokenSuffix),
              const SizedBox(height: 6),
              Text(
                context.tr('card_no_pan_note'),
                style: AppText.caption1.copyWith(fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: 16),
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

  void _showLimitSheet(BuildContext context, AppStore store, PaymentCard card) {
    int tempLimitCentimes =
        card.monthlyLimitCentimes.clamp(5000, 2500000); // $50..$25,000
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('limit'), style: AppText.title2),
                const SizedBox(height: 6),
                const Text(
                  'Adjust the monthly spending limit for this card.',
                  style: AppText.footnote,
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    Money.format(tempLimitCentimes, Currency.usd),
                    style: AppText.display.copyWith(color: AppColors.primary),
                  ),
                ),
                Slider(
                  value: Money.toDisplayDouble(tempLimitCentimes),
                  min: 50,
                  max: 25000,
                  divisions: 100,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setModalState(
                    () => tempLimitCentimes = (v.round()) * 100,
                  ),
                ),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('\$50.00', style: AppText.caption1),
                    Text('\$25,000.00', style: AppText.caption1),
                  ],
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: context.tr('save_limit'),
                  onPressed: () {
                    store.updateCardLimit(card.id, tempLimitCentimes);
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Card limit updated')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhysicalCardPromo extends StatelessWidget {
  final VoidCallback onOrder;
  const _PhysicalCardPromo({required this.onOrder});

  @override
  Widget build(BuildContext context) {
    const preview = PaymentCard(
      id: 'preview_physical',
      kind: CardKind.physical,
      holder: 'John Doe',
      token: 'tok_fin_preview_physical',
      last4: '3971',
      expiry: '05/27',
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SizedBox(height: 8),
          const FinEaseCardWidget(card: preview),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.stroke),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Physical card', style: AppText.heading),
                    Text('50.00 USD', style: AppText.subheadingSemibold),
                  ],
                ),
                SizedBox(height: 12),
                _PerkRow(text: 'All the benefits of the virtual card.'),
                SizedBox(height: 8),
                _PerkRow(text: 'Support large ATM withdrawals.'),
                SizedBox(height: 8),
                _PerkRow(text: 'No monthly or annual fees.'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Order physical card',
            onPressed: onOrder,
          ),
        ],
      ),
    );
  }
}

class _PerkRow extends StatelessWidget {
  final String text;
  const _PerkRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle_rounded,
            size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppText.footnoteMedium)),
      ],
    );
  }
}

class _CardActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  const _CardActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: highlighted ? AppColors.primary : AppColors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: highlighted ? AppColors.primary : AppColors.primary,
              ),
            ),
            child: Icon(
              icon,
              size: 22,
              color: highlighted ? AppColors.white : AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: AppText.caption1.copyWith(color: AppColors.heading)),
        ],
      ),
    );
  }
}

class _CopyableDetail extends StatelessWidget {
  final String label;
  final String value;
  const _CopyableDetail(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.caption1),
              const SizedBox(height: 2),
              Text(value, style: AppText.subheadingSemibold),
            ],
          ),
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$label copied')),
              );
            },
            icon: const Icon(Icons.copy_rounded,
                size: 18, color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

class _OrderStatusTrackerCard extends StatelessWidget {
  final PaymentCard card;
  final VoidCallback onAdvance;

  const _OrderStatusTrackerCard({
    required this.card,
    required this.onAdvance,
  });

  @override
  Widget build(BuildContext context) {
    final stages = <(CardOrderStatus, String, IconData)>[
      (
        CardOrderStatus.ordered,
        context.tr('card_order_ordered'),
        Icons.receipt_long_rounded,
      ),
      (
        CardOrderStatus.producing,
        context.tr('card_order_producing'),
        Icons.precision_manufacturing_outlined,
      ),
      (
        CardOrderStatus.shipped,
        context.tr('card_order_shipped'),
        Icons.local_shipping_outlined,
      ),
      (
        CardOrderStatus.delivered,
        context.tr('card_order_delivered'),
        Icons.check_circle_rounded,
      ),
    ];
    final currentIdx = stages
        .indexWhere((s) => s.$1 == card.orderStatus)
        .clamp(0, stages.length - 1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('card_order_tracking_title'),
                  style: AppText.footnoteSemibold,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (card.deliveryAddress != null &&
              card.deliveryAddress!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              card.deliveryAddress!,
              style: AppText.caption1,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: List.generate(stages.length, (i) {
              final reached = i <= currentIdx;
              final stage = stages[i];
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: reached
                            ? AppColors.primary
                            : AppColors.background,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: reached
                              ? AppColors.primary
                              : AppColors.stroke,
                        ),
                      ),
                      child: Icon(
                        stage.$3,
                        size: 15,
                        color: reached ? AppColors.white : AppColors.body,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stage.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppText.caption1.copyWith(
                        fontSize: 10,
                        color: reached ? AppColors.primary : AppColors.body,
                        fontWeight:
                            reached ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          if (card.orderStatus != CardOrderStatus.delivered && !card.isLost) ...[
            const SizedBox(height: 12),
            SecondaryButton(
              height: 40,
              label: context.tr('card_order_advance_demo'),
              leading: const Icon(
                Icons.fast_forward_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              onPressed: onAdvance,
            ),
          ],
        ],
      ),
    );
  }
}

/// Card Management screen matching Figma `Card settings Screen` (`177:10173`).
class CardManagementScreen extends StatelessWidget {
  final String cardId;

  const CardManagementScreen({super.key, required this.cardId});

  Future<void> _confirmAndReportLost(
    BuildContext context,
    AppStore store,
    PaymentCard card,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('card_report_lost')),
        content: Text(context.tr('card_report_lost_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              context.tr('card_report_lost'),
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final pinOk = await showPasscodeVerificationSheet(
      context,
      onVerifyDetailed: store.verifyPinDetailed,
      onSetNewPin: store.setPin,
      requiresPinReset: store.requiresPinReset,
      isLocked: store.isPinLocked,
      lockRemaining: store.pinLockRemaining,
      biometricsAvailable: store.biometricsEnabled,
      onBiometricUnlock: () => store.authenticateWithBiometrics(
        reason: context.tr('biometric_reason'),
      ),
      title: context.tr('card_report_lost'),
    );
    if (!pinOk || !context.mounted) return;

    await store.reportCardLost(card.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('card_reported_lost_msg'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final card = store.cards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) {
      return const Scaffold(body: Center(child: Text('Card not found')));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const FinEaseTopBar(title: 'Card management'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  FinEaseCardWidget(card: card),
                  const SizedBox(height: 20),
                  const Text('Payment settings', style: AppText.footnoteSemibold),
                  const SizedBox(height: 8),
                  Material(
                    color: AppColors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.stroke),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          value: card.onlinePayments,
                          activeThumbColor: AppColors.primary,
                          title: const Text('Online payments',
                              style: AppText.subheadingSemibold),
                          subtitle: const Text(
                              'Allow e-commerce & recurring charges',
                              style: AppText.caption1),
                          onChanged: card.isLost
                              ? null
                              : (v) => store.updateCardSettings(
                                    card.id,
                                    onlinePayments: v,
                                  ),
                        ),
                        const Divider(),
                        SwitchListTile.adaptive(
                          value: card.contactless,
                          activeThumbColor: AppColors.primary,
                          title: const Text('Contactless / Tap to Pay',
                              style: AppText.subheadingSemibold),
                          subtitle: const Text('Tap-to-pay at terminals',
                              style: AppText.caption1),
                          onChanged: card.isLost
                              ? null
                              : (v) => store.updateCardSettings(
                                    card.id,
                                    contactless: v,
                                  ),
                        ),
                        const Divider(),
                        SwitchListTile.adaptive(
                          value: card.atmWithdrawals,
                          activeThumbColor: AppColors.primary,
                          title: const Text('ATM withdrawals',
                              style: AppText.subheadingSemibold),
                          subtitle: const Text('Enable cash withdrawals',
                              style: AppText.caption1),
                          onChanged: card.isLost
                              ? null
                              : (v) => store.updateCardSettings(
                                    card.id,
                                    atmWithdrawals: v,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Material(
                    color: AppColors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.stroke),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.primary,
                          ),
                          title: const Text('Modify billing address',
                              style: AppText.subheadingSemibold),
                          subtitle: Text(
                            store.user?.address ?? '420 Market Street',
                            style: AppText.caption1,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Billing address synced from Profile details',
                              ),
                            ),
                          ),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(
                            Icons.autorenew_rounded,
                            color: AppColors.primary,
                          ),
                          title: const Text('Reissue card',
                              style: AppText.subheadingSemibold),
                          subtitle: const Text(
                            'Generate a fresh card number instantly',
                            style: AppText.caption1,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () async {
                            await store.createVirtualCard();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Replacement card issued'),
                              ),
                            );
                          },
                        ),
                        if (!card.isLost) ...[
                          const Divider(),
                          ListTile(
                            leading: const Icon(
                              Icons.report_problem_outlined,
                              color: AppColors.error,
                            ),
                            title: Text(
                              context.tr('card_report_lost'),
                              style: AppText.subheadingSemibold
                                  .copyWith(color: AppColors.error),
                            ),
                            subtitle: Text(
                              context.tr('card_report_lost_sub'),
                              style: AppText.caption1,
                            ),
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.error,
                            ),
                            onTap: () =>
                                _confirmAndReportLost(context, store, card),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SecondaryButton(
                    label: 'Delete card',
                    borderColor: AppColors.error,
                    textColor: AppColors.error,
                    onPressed: store.cards.length <= 1
                        ? () => ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'You must keep at least one active card.',
                                ),
                              ),
                            )
                        : () async {
                            await store.deleteCard(card.id);
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
