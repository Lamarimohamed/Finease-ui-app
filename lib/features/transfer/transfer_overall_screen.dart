import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../bills/bills_screen.dart';
import '../cards/tap_to_pay_screen.dart';
import '../home/home_screen.dart';
import '../qr/demo_merchant_qr_screen.dart';
import '../qr/receive_qr_screen.dart';
import '../qr/scan_to_pay_screen.dart';
import '../subscriptions/subscriptions_screen.dart';
import '../topup/phone_topup_screen.dart';
import 'beneficiaries_screen.dart';
import 'transfer_form_screen.dart';

/// Transfer hub tab matching Figma `Transfer overall screen` (`188:12357`),
/// enriched with a structured FinEase icon service grid.
class TransferOverallScreen extends StatefulWidget {
  const TransferOverallScreen({super.key});

  @override
  State<TransferOverallScreen> createState() => _TransferOverallScreenState();
}

class _TransferOverallScreenState extends State<TransferOverallScreen> {
  final _searchCtrl = TextEditingController();
  int _tab = 0; // 0: Standard transfer, 1: Own transfer

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final query = _searchCtrl.text.trim().toLowerCase();
    final isAr = context.isArabic;

    final contacts = store.contacts.where((c) {
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.accountNumber.contains(query);
    }).toList();

    final transferTxs = store.allTransactionsSorted.where((t) {
      final isTransfer =
          t.type == TxType.transferOut || t.type == TxType.transferIn;
      if (!isTransfer) return false;
      if (query.isEmpty) return true;
      return t.title.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      context.tr('transfer'),
                      style: AppText.largeTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TransferFormScreen(
                          initialOwnTransfer: _tab == 1,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.add, size: 18, color: AppColors.primary),
                    label: Text(
                      context.tr('add_new'),
                      style: AppText.footnoteSemibold.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search, size: 18, color: AppColors.body),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        style: AppText.subheading,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: context.tr('search_contacts'),
                          hintStyle: AppText.footnote,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FinEaseSegmentedPicker(
                options: [
                  context.tr('standard_transfer'),
                  context.tr('own_transfer'),
                ],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),

            const SizedBox(height: 12),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  // Structured Real-Icon Services Card (2 rows x 4 crisp tiles)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.qr_code_scanner_rounded,
                                label: context.tr('stp_title'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ScanToPayScreen(),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.qr_code_2_rounded,
                                label: context.tr('receive_qr_short'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ReceiveQrScreen(),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.receipt_long_rounded,
                                label: context.tr('bills_ccp_title'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const BillsScreen(),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.smartphone_rounded,
                                label: context.tr('phone_topup_title'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const PhoneTopUpScreen(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.subscriptions_rounded,
                                label: context.tr('sub_title'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const SubscriptionsScreen(),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.contactless_rounded,
                                label: context.tr('svc_tap_short'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const TapToPayScreen(),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.storefront_rounded,
                                label: context.tr('svc_merchant_short'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const DemoMerchantQrScreen(),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _ServiceIconTile(
                                icon: Icons.people_outline_rounded,
                                label: context.tr('ben_title'),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const BeneficiariesScreen(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (_tab == 0) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.tr('contacts'),
                          style: AppText.footnoteSemibold,
                        ),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BeneficiariesScreen(),
                            ),
                          ),
                          child: Text(
                            context.tr('ben_manage'),
                            style: AppText.caption1.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 86,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: contacts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (_, i) {
                          final c = contacts[i];
                          return GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    TransferFormScreen(initialContact: c),
                              ),
                            ),
                            child: SizedBox(
                              width: 68,
                              child: Column(
                                children: [
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryLight,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      c.initials,
                                      style: AppText.subheadingSemibold
                                          .copyWith(color: AppColors.primary),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    c.name.split(' ').first,
                                    style: AppText.caption1.copyWith(
                                      color: AppColors.heading,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    Text(context.tr('your_wallets'),
                        style: AppText.footnoteSemibold),
                    const SizedBox(height: 10),
                    Material(
                      color: AppColors.white,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.stroke),
                      ),
                      child: Column(
                        children: Currency.all.take(4).map((c) {
                          final bal = store.balancesCentimes[c.code] ?? 0;
                          return ListTile(
                            leading: CurrencyFlag(currency: c, width: 26, height: 19),
                            title: Text(c.localizedName(isAr),
                                style: AppText.subheadingSemibold),
                            subtitle: Text(
                              Money.format(bal, c),
                              style: AppText.footnote,
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const TransferFormScreen(
                                  initialOwnTransfer: true,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],

                  Text(context.tr('recent_transfers'),
                      style: AppText.footnoteSemibold),
                  const SizedBox(height: 8),
                  if (transferTxs.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Text(
                        context.tr('no_transactions'),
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
                        children: transferTxs.asMap().entries.map((e) {
                          final isLast = e.key == transferTxs.length - 1;
                          return Column(
                            children: [
                              TransactionTile(
                                tx: e.value,
                                onTap: () => showTransactionDetailSheet(
                                  context,
                                  e.value,
                                ),
                              ),
                              if (!isLast) const Divider(indent: 58, endIndent: 12),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: context.tr('transfer_now'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TransferFormScreen(
                          initialOwnTransfer: _tab == 1,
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

class _ServiceIconTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ServiceIconTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 22, color: AppColors.primary),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.caption1.copyWith(
                fontSize: 10.5,
                color: AppColors.heading,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
