import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Structured Help & FAQ screen localized in English & Arabic.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final faqs = <(IconData, String, String)>[
      (
        Icons.account_balance_outlined,
        context.tr('help_q_deposits'),
        context.tr('help_a_deposits'),
      ),
      (
        Icons.lock_outline_rounded,
        context.tr('help_q_pin'),
        context.tr('help_a_pin'),
      ),
      (
        Icons.verified_user_outlined,
        context.tr('help_q_kyc'),
        context.tr('help_a_kyc'),
      ),
      (
        Icons.receipt_long_rounded,
        context.tr('help_q_bills'),
        context.tr('help_a_bills'),
      ),
      (
        Icons.credit_card_rounded,
        context.tr('help_q_cards'),
        context.tr('help_a_cards'),
      ),
      (
        Icons.shield_outlined,
        context.tr('help_q_demo'),
        context.tr('help_a_demo'),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(title: context.tr('help_support')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Support contact card
                  Material(
                    color: AppColors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.stroke),
                    ),
                    child: ListTile(
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      title: Text(
                        context.tr('help_contact_title'),
                        style: AppText.subheadingSemibold,
                      ),
                      subtitle: const Text(
                        'support@finease.app • 24/7',
                        style: AppText.caption1,
                      ),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        onPressed: () {
                          Clipboard.setData(
                            const ClipboardData(text: 'support@finease.app'),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.tr('copied'))),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    context.tr('help_faq_section'),
                    style: AppText.footnoteSemibold,
                  ),
                  const SizedBox(height: 8),
                  ...faqs.map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: AppColors.white,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.stroke),
                        ),
                        child: ExpansionTile(
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              f.$1,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ),
                          title: Text(
                            f.$2,
                            style: AppText.footnoteSemibold,
                          ),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          children: [
                            Text(f.$3, style: AppText.footnote),
                          ],
                        ),
                      ),
                    ),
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
