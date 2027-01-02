import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';

/// Reusable payment source selector letting the user pay from their Finease
/// DZD wallet OR any saved active card (Edahabia, CIB, Visa, Finease virtual/physical).
///
/// Uses real Material icons and text-only labels (no third-party logos).
class PaymentSourcePicker extends StatelessWidget {
  final AppStore store;

  /// `null` means Finease DZD Wallet; non-null is a saved [PaymentCard.id].
  final String? selectedCardId;
  final ValueChanged<String?> onChanged;
  final bool includeWallet;

  const PaymentSourcePicker({
    super.key,
    required this.store,
    required this.selectedCardId,
    required this.onChanged,
    this.includeWallet = true,
  });

  static String describeSource(
    BuildContext context,
    AppStore store,
    String? cardId,
  ) {
    if (cardId == null) {
      return '${context.tr('wallet_source_label')} (DZD)';
    }
    final card = store.cards.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return '${context.tr('wallet_source_label')} (DZD)';
    return '${card.displayName} •••• ${card.safeLast4}';
  }

  @override
  Widget build(BuildContext context) {
    final dzd = Currency.byCode('DZD');
    final dzdBalance = store.balancesCentimes['DZD'] ?? 0;
    final defaultId = store.defaultPaymentCard?.id;
    final usableCards = [...store.usablePaymentCards]
      ..sort((a, b) {
        if (a.id == defaultId) return -1;
        if (b.id == defaultId) return 1;
        return 0;
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('payment_source_title'),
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
              if (includeWallet)
                _SourceTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: '${context.tr('wallet_source_label')} (DZD)',
                  subtitle: Money.format(dzdBalance, dzd),
                  selected: selectedCardId == null,
                  onTap: () => onChanged(null),
                ),
              for (var i = 0; i < usableCards.length; i++) ...[
                if (includeWallet || i > 0) const Divider(height: 1),
                _SourceTile(
                  icon: usableCards[i].isLinked
                      ? Icons.credit_card_rounded
                      : Icons.style_outlined,
                  title:
                      '${usableCards[i].displayName} •••• ${usableCards[i].safeLast4}',
                  subtitle: usableCards[i].id == defaultId
                      ? '${usableCards[i].networkLabel} • ${context.tr('card_default_badge')}'
                      : usableCards[i].networkLabel,
                  isDefault: usableCards[i].id == defaultId,
                  selected: selectedCardId == usableCards[i].id,
                  onTap: () => onChanged(usableCards[i].id),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDefault;
  final VoidCallback onTap;

  const _SourceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    this.isDefault = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.primaryLight,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: selected ? AppColors.white : AppColors.primary,
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppText.footnoteSemibold,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isDefault) ...[
            const SizedBox(width: 4),
            const Icon(
              Icons.star_rounded,
              size: 14,
              color: AppColors.primary,
            ),
          ],
        ],
      ),
      subtitle: Text(
        subtitle,
        style: AppText.caption1,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Icon(
        selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_off_rounded,
        color: selected ? AppColors.primary : AppColors.body,
        size: 20,
      ),
    );
  }
}
