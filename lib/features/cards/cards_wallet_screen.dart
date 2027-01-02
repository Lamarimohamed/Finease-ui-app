import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';
import 'cards_screen.dart';
import 'link_card_screen.dart';

/// Unified "My Cards Wallet" hub holding all cards in one place:
/// - Edahabia (CCP)
/// - CIB (any Algerian bank)
/// - Visa (Demo)
/// - Finease virtual & physical cards
///
/// Reuses [FinEaseCardWidget] and supports set default, rename, and
/// PIN-protected removal with real Material icons and text-only labels.
class CardsWalletScreen extends StatefulWidget {
  const CardsWalletScreen({super.key});

  @override
  State<CardsWalletScreen> createState() => _CardsWalletScreenState();
}

enum _WalletCardFilter { all, finease, edahabia, cib, visa }

class _CardsWalletScreenState extends State<CardsWalletScreen> {
  _WalletCardFilter _filter = _WalletCardFilter.all;

  List<PaymentCard> _applyFilter(List<PaymentCard> all) {
    return switch (_filter) {
      _WalletCardFilter.all => all,
      _WalletCardFilter.finease =>
        all.where((c) => c.network == CardNetwork.finease).toList(),
      _WalletCardFilter.edahabia =>
        all.where((c) => c.network == CardNetwork.edahabia).toList(),
      _WalletCardFilter.cib =>
        all.where((c) => c.network == CardNetwork.cib).toList(),
      _WalletCardFilter.visa =>
        all.where((c) => c.network == CardNetwork.visa).toList(),
    };
  }

  Future<void> _showRenameDialog(AppStore store, PaymentCard card) async {
    final ctrl = TextEditingController(text: card.nickname ?? '');
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('card_rename')),
        content: FinEaseInput(
          label: context.tr('card_nickname_label'),
          hint: context.tr('card_nickname_hint'),
          controller: ctrl,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(context.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(context.tr('save')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated == null || !mounted) return;
    await store.renameCard(card.id, updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('card_renamed_msg'))),
    );
  }

  Future<void> _removeCardWithPin(AppStore store, PaymentCard card) async {
    if (store.cards.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('card_keep_one_msg'))),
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
      title: context.tr('card_remove_pin_title'),
    );
    if (!pinOk || !mounted) return;
    await store.deleteCard(card.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('card_removed_msg'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final defaultId = store.defaultPaymentCard?.id;
    final visible = _applyFilter(store.cards);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('cards_wallet_title'),
              trailing: IconButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LinkCardScreen()),
                ),
                icon: const Icon(
                  Icons.add_card_rounded,
                  color: AppColors.primary,
                ),
                tooltip: context.tr('card_link_title'),
              ),
            ),
            // Filter chips bar
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _FilterChipItem(
                    label: '${context.tr('tx_filter_all')} (${store.cards.length})',
                    selected: _filter == _WalletCardFilter.all,
                    onTap: () => setState(() => _filter = _WalletCardFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipItem(
                    label: 'Finease',
                    selected: _filter == _WalletCardFilter.finease,
                    onTap: () =>
                        setState(() => _filter = _WalletCardFilter.finease),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipItem(
                    label: 'Edahabia',
                    selected: _filter == _WalletCardFilter.edahabia,
                    onTap: () =>
                        setState(() => _filter = _WalletCardFilter.edahabia),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipItem(
                    label: 'CIB',
                    selected: _filter == _WalletCardFilter.cib,
                    onTap: () => setState(() => _filter = _WalletCardFilter.cib),
                  ),
                  const SizedBox(width: 8),
                  _FilterChipItem(
                    label: 'Visa',
                    selected: _filter == _WalletCardFilter.visa,
                    onTap: () =>
                        setState(() => _filter = _WalletCardFilter.visa),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: visible.isEmpty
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
                                Icons.credit_card_off_outlined,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.tr('cards_wallet_empty'),
                              style: AppText.footnote,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            PrimaryButton(
                              label: context.tr('card_link_title'),
                              leading: const Icon(
                                Icons.add_card_rounded,
                                size: 18,
                                color: AppColors.white,
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const LinkCardScreen(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: visible.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) {
                        if (i == visible.length) {
                          return SecondaryButton(
                            label: context.tr('card_link_title'),
                            leading: const Icon(
                              Icons.add_card_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LinkCardScreen(),
                              ),
                            ),
                          );
                        }
                        final card = visible[i];
                        final isDefault = card.id == defaultId;
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDefault
                                  ? AppColors.primary
                                  : AppColors.stroke,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FinEaseCardWidget(card: card),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          card.displayName,
                                          style: AppText.subheadingSemibold,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${card.networkLabel} • •••• ${card.safeLast4} • ${card.expiry}',
                                          style: AppText.caption1,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryLight,
                                        borderRadius: BorderRadius.circular(100),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 13,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            context.tr('card_default_badge'),
                                            style: AppText.caption1.copyWith(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(height: 1),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: _WalletCardAction(
                                      icon: isDefault
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      label: context.tr('card_set_default'),
                                      enabled: card.isUsable && !isDefault,
                                      onTap: () => store.setDefaultCard(card.id),
                                    ),
                                  ),
                                  Expanded(
                                    child: _WalletCardAction(
                                      icon: Icons.edit_outlined,
                                      label: context.tr('card_rename'),
                                      onTap: () => _showRenameDialog(store, card),
                                    ),
                                  ),
                                  Expanded(
                                    child: _WalletCardAction(
                                      icon: Icons.tune_rounded,
                                      label: context.tr('settings'),
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => CardManagementScreen(
                                            cardId: card.id,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _WalletCardAction(
                                      icon: Icons.delete_outline_rounded,
                                      label: context.tr('card_remove'),
                                      danger: true,
                                      onTap: () =>
                                          _removeCardWithPin(store, card),
                                    ),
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
        ),
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: AppText.caption1.copyWith(
          color: selected ? AppColors.white : AppColors.heading,
          fontWeight: FontWeight.w600,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.white,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.stroke,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _WalletCardAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool danger;

  const _WalletCardAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? AppColors.body.withValues(alpha: 0.45)
        : (danger ? AppColors.error : AppColors.primary);
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.caption1.copyWith(
                fontSize: 10,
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
