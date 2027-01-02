import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/subscriptions_config.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../../shared/widgets/payment_source_picker.dart';
import '../wallet/transaction_receipt_sheet.dart';

/// Online Subscriptions screen (Feature B):
/// - Catalog loaded from `assets/config/subscriptions_catalog.json`
///   (streaming, music, games, cloud, software) + "Add custom subscription"
/// - Choose plan & payment source (wallet or saved card), review, 6-digit PIN, receipt
/// - Auto-renew with next billing date & 3-day reminder badge/notification
/// - Pause, resume, cancel, change payment card, payment history, and single-retry demo renewal
class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  static const _uuid = Uuid();

  int _tab = 0; // 0: Catalog, 1: My Subscriptions
  String _categoryFilter = 'all';
  SubscriptionsCatalogConfig? _catalog;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    final cfg = await SubscriptionsCatalogConfig.load();
    if (!mounted) return;
    setState(() => _catalog = cfg);
    context.read<AppStore>().checkSubscriptionReminders();
  }

  IconData _categoryIcon(String cat) => switch (cat) {
        'streaming' => Icons.movie_outlined,
        'music' => Icons.music_note_rounded,
        'games' => Icons.sports_esports_outlined,
        'cloud' => Icons.cloud_outlined,
        'software' => Icons.apps_rounded,
        _ => Icons.subscriptions_rounded,
      };

  String _formatDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> _openSubscribeSheet(
    AppStore store, {
    required String serviceId,
    required String serviceName,
    required String category,
    required List<SubscriptionPlanOption> plans,
  }) async {
    final isAr = context.isArabic;
    final dzd = Currency.byCode('DZD');
    var selectedPlan = plans.first;
    String? selectedCardId = store.defaultPaymentCard?.id;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _categoryIcon(category),
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(serviceName, style: AppText.title2),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  context.tr('sub_choose_plan'),
                  style: AppText.footnoteSemibold,
                ),
                const SizedBox(height: 8),
                ...plans.map((p) {
                  final active = p.id == selectedPlan.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: active ? AppColors.primaryLight : AppColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: active ? AppColors.primary : AppColors.stroke,
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        onTap: () => setSheet(() => selectedPlan = p),
                        title: Text(
                          p.localizedName(isAr),
                          style: AppText.footnoteSemibold,
                        ),
                        subtitle: Text(
                          p.cycle == SubscriptionCycle.yearly
                              ? context.tr('sub_yearly')
                              : context.tr('sub_monthly'),
                          style: AppText.caption1,
                        ),
                        trailing: Text(
                          Money.format(p.priceDzdCentimes, dzd),
                          style: AppText.subheadingSemibold.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                PaymentSourcePicker(
                  store: store,
                  selectedCardId: selectedCardId,
                  onChanged: (id) => setSheet(() => selectedCardId = id),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: context.tr('confirm_authorize'),
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final dzdBal = store.balancesCentimes['DZD'] ?? 0;
    if (selectedPlan.priceDzdCentimes > dzdBal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('bills_insufficient_dzd'))),
      );
      return;
    }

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
      title: serviceName,
    );
    if (!pinOk || !mounted) return;

    final sourceLabel = PaymentSourcePicker.describeSource(
      context,
      store,
      selectedCardId,
    );
    final res = await store.subscribeToPlan(
      serviceId: serviceId,
      serviceName: serviceName,
      category: category,
      planName: selectedPlan.localizedName(isAr),
      amountCentimes: selectedPlan.priceDzdCentimes,
      cycle: selectedPlan.cycle,
      paymentCardId: selectedCardId,
      paymentSourceLabel: sourceLabel,
      idempotencyKey: _uuid.v4(),
    );
    if (!mounted) return;
    if (res.ledger.success && res.ledger.transaction != null) {
      setState(() => _tab = 1);
      showTransactionReceiptSheet(
        context,
        res.ledger.transaction!,
        isDemoLedger: store.isDemoLedger,
      );
    }
  }

  Future<void> _openCustomSubscriptionSheet(AppStore store) async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '1000');
    var cycle = SubscriptionCycle.monthly;
    String? error;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('sub_add_custom'), style: AppText.title2),
                const SizedBox(height: 12),
                FinEaseInput(
                  label: context.tr('sub_custom_name'),
                  hint: 'e.g. Gym / Cloud Pro',
                  controller: nameCtrl,
                  errorText: error,
                ),
                const SizedBox(height: 12),
                FinEaseInput(
                  label: context.tr('sub_custom_price'),
                  hint: '1000',
                  controller: priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                FinEaseSegmentedPicker(
                  options: [
                    context.tr('sub_monthly'),
                    context.tr('sub_yearly'),
                  ],
                  selectedIndex: cycle == SubscriptionCycle.monthly ? 0 : 1,
                  onChanged: (i) => setSheet(
                    () => cycle = i == 0
                        ? SubscriptionCycle.monthly
                        : SubscriptionCycle.yearly,
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: context.tr('continue'),
                  onPressed: () {
                    final amt = Money.parseToCentimes(priceCtrl.text) ?? 0;
                    if (nameCtrl.text.trim().isEmpty || amt <= 0) {
                      setSheet(() => error = context.tr('sub_custom_invalid'));
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final customName = nameCtrl.text.trim();
    final customAmt = Money.parseToCentimes(priceCtrl.text) ?? 0;
    nameCtrl.dispose();
    priceCtrl.dispose();

    if (ok != true || !mounted || customName.isEmpty || customAmt <= 0) return;

    await _openSubscribeSheet(
      store,
      serviceId: 'custom_${_uuid.v4()}',
      serviceName: '$customName (Demo)',
      category: 'custom',
      plans: [
        SubscriptionPlanOption(
          id: 'custom_plan',
          nameEn: cycle == SubscriptionCycle.yearly
              ? 'Custom Yearly'
              : 'Custom Monthly',
          nameAr: cycle == SubscriptionCycle.yearly
              ? 'اشتراك سنوي مخصص'
              : 'اشتراك شهري مخصص',
          cycle: cycle,
          priceDzdCentimes: customAmt,
        ),
      ],
    );
  }

  Future<void> _changePaymentSourceSheet(
    AppStore store,
    UserSubscription sub,
  ) async {
    String? cardId = sub.paymentCardId;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('sub_change_card'), style: AppText.title2),
                const SizedBox(height: 12),
                PaymentSourcePicker(
                  store: store,
                  selectedCardId: cardId,
                  onChanged: (id) => setSheet(() => cardId = id),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: context.tr('save'),
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final label = PaymentSourcePicker.describeSource(context, store, cardId);
    await store.changeSubscriptionPaymentSource(
      sub.id,
      paymentCardId: cardId,
      paymentSourceLabel: label,
    );
  }

  void _showHistorySheet(UserSubscription sub) {
    final dzd = Currency.byCode(sub.currency);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${sub.serviceName} • ${context.tr('sub_history')}',
                style: AppText.heading,
              ),
              const SizedBox(height: 12),
              if (sub.history.isEmpty)
                Text(context.tr('no_transactions'), style: AppText.footnote)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: sub.history.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final h = sub.history[i];
                      final isFailed = h.status == 'failed';
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          isFailed
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          color: isFailed ? AppColors.error : AppColors.primary,
                        ),
                        title: Text(
                          Money.format(h.amountCentimes, dzd),
                          style: AppText.footnoteSemibold,
                        ),
                        subtitle: Text(
                          '${_formatDate(h.date)} • ${h.sourceLabel} • ${h.status}',
                          style: AppText.caption1,
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final isAr = context.isArabic;
    final dzd = Currency.byCode('DZD');
    final services = (_catalog?.services ?? const <SubscriptionCatalogItem>[])
        .where((s) => _categoryFilter == 'all' || s.category == _categoryFilter)
        .toList();

    final categories = <(String, String, IconData)>[
      ('all', context.tr('tx_filter_all'), Icons.grid_view_rounded),
      ('streaming', context.tr('sub_cat_streaming'), Icons.movie_outlined),
      ('music', context.tr('sub_cat_music'), Icons.music_note_rounded),
      ('games', context.tr('sub_cat_games'), Icons.sports_esports_outlined),
      ('cloud', context.tr('sub_cat_cloud'), Icons.cloud_outlined),
      ('software', context.tr('sub_cat_software'), Icons.apps_rounded),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('sub_title'),
              trailing: IconButton(
                onPressed: () => _openCustomSubscriptionSheet(store),
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  color: AppColors.primary,
                ),
                tooltip: context.tr('sub_add_custom'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: FinEaseSegmentedPicker(
                options: [
                  context.tr('sub_catalog_tab'),
                  '${context.tr('sub_my_tab')} (${store.subscriptions.length})',
                ],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            if (_tab == 0) ...[
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = categories[i];
                    final active = _categoryFilter == cat.$1;
                    return ChoiceChip(
                      avatar: Icon(
                        cat.$3,
                        size: 16,
                        color: active ? AppColors.white : AppColors.primary,
                      ),
                      label: Text(
                        cat.$2,
                        style: AppText.caption1.copyWith(
                          color: active ? AppColors.white : AppColors.heading,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      selected: active,
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.white,
                      side: BorderSide(
                        color: active ? AppColors.primary : AppColors.stroke,
                      ),
                      onSelected: (_) =>
                          setState(() => _categoryFilter = cat.$1),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: services.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    if (i == services.length) {
                      return SecondaryButton(
                        label: context.tr('sub_add_custom'),
                        leading: const Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        onPressed: () => _openCustomSubscriptionSheet(store),
                      );
                    }
                    final svc = services[i];
                    final fromPrice = svc.plans.first.priceDzdCentimes;
                    return Material(
                      color: AppColors.white,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.stroke),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _categoryIcon(svc.category),
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        title: Text(
                          svc.localizedName(isAr),
                          style: AppText.subheadingSemibold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${svc.localizedDescription(isAr)} • ${Money.format(fromPrice, dzd)}',
                          style: AppText.caption1,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openSubscribeSheet(
                          store,
                          serviceId: svc.id,
                          serviceName: svc.localizedName(isAr),
                          category: svc.category,
                          plans: svc.plans,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ] else ...[
              Expanded(
                child: store.subscriptions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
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
                                child: const Icon(
                                  Icons.subscriptions_outlined,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                context.tr('sub_empty'),
                                style: AppText.footnote,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: store.subscriptions.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final sub = store.subscriptions[i];
                          final dueSoon = sub.isDueWithinDays(DateTime.now(), 3);
                          final statusColor = switch (sub.status) {
                            SubscriptionStatus.active => AppColors.primary,
                            SubscriptionStatus.paused => Colors.orange.shade700,
                            SubscriptionStatus.cancelled => AppColors.body,
                            SubscriptionStatus.paymentFailed => AppColors.error,
                          };
                          final statusText = switch (sub.status) {
                            SubscriptionStatus.active =>
                              context.tr('sub_status_active'),
                            SubscriptionStatus.paused =>
                              context.tr('sub_status_paused'),
                            SubscriptionStatus.cancelled =>
                              context.tr('sub_status_cancelled'),
                            SubscriptionStatus.paymentFailed =>
                              context.tr('sub_status_failed'),
                          };
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.stroke),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: const BoxDecoration(
                                        color: AppColors.primaryLight,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _categoryIcon(sub.category),
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            sub.serviceName,
                                            style: AppText.subheadingSemibold,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            '${sub.planName} • ${Money.format(sub.amountCentimes, dzd)}',
                                            style: AppText.caption1,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(100),
                                      ),
                                      child: Text(
                                        statusText,
                                        style: AppText.caption1.copyWith(
                                          color: statusColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.event_repeat_rounded,
                                      size: 15,
                                      color: AppColors.body,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${context.tr('sub_next_billing')}: ${_formatDate(sub.nextBillingDate)}',
                                        style: AppText.caption1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (dueSoon)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.orange.withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          context.tr('sub_due_soon'),
                                          style: AppText.caption1.copyWith(
                                            fontSize: 10,
                                            color: Colors.orange.shade800,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.credit_card_outlined,
                                      size: 15,
                                      color: AppColors.body,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        sub.paymentSourceLabel,
                                        style: AppText.caption1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                const Divider(height: 1),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (sub.status == SubscriptionStatus.active)
                                      _SubActionChip(
                                        icon: Icons.pause_circle_outline_rounded,
                                        label: context.tr('sub_pause'),
                                        onTap: () =>
                                            store.pauseSubscription(sub.id),
                                      ),
                                    if (sub.status == SubscriptionStatus.paused)
                                      _SubActionChip(
                                        icon: Icons.play_circle_outline_rounded,
                                        label: context.tr('sub_resume'),
                                        onTap: () =>
                                            store.resumeSubscription(sub.id),
                                      ),
                                    if (sub.status !=
                                        SubscriptionStatus.cancelled) ...[
                                      _SubActionChip(
                                        icon: Icons.credit_card_rounded,
                                        label: context.tr('sub_change_card'),
                                        onTap: () => _changePaymentSourceSheet(
                                            store, sub),
                                      ),
                                      _SubActionChip(
                                        icon: Icons.autorenew_rounded,
                                        label: context.tr('sub_renew_demo'),
                                        onTap: () async {
                                          final r = await store
                                              .processSubscriptionRenewal(
                                            sub.id,
                                          );
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                r.charged
                                                    ? context.tr(
                                                        'sub_renewed_msg')
                                                    : context.tr(
                                                        'sub_renew_failed_msg'),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      _SubActionChip(
                                        icon: Icons.cancel_outlined,
                                        label: context.tr('sub_cancel'),
                                        danger: true,
                                        onTap: () =>
                                            store.cancelSubscription(sub.id),
                                      ),
                                    ],
                                    _SubActionChip(
                                      icon: Icons.history_rounded,
                                      label: context.tr('sub_history'),
                                      onTap: () => _showHistorySheet(sub),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _SubActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(100),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppText.caption1.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
