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
import '../home/home_screen.dart';
import '../qr/qr_scanner_screen.dart';
import '../qr/receive_qr_screen.dart';
import '../topup/phone_topup_screen.dart';
import 'transfer_form_screen.dart';

/// Transfer hub tab matching Figma `Transfer overall screen` (`188:12357`).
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
                  Text(context.tr('transfer'), style: AppText.largeTitle),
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

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      height: 40,
                      label: context.tr('scan_qr'),
                      onPressed: () async {
                        final demoSample = const FineaseQrPayload(
                          kind: 'p2p',
                          identifier: '160098765432',
                          displayName: 'Yasmine Mansouri',
                          phone: '+213661102030',
                          amountCentimes: 250000,
                          currency: 'DZD',
                        ).encode();
                        final raw = await Navigator.of(context).push<String>(
                          MaterialPageRoute(
                            builder: (_) => QrScannerScreen(
                              title: context.tr('scan_qr'),
                              demoSamplePayload: demoSample,
                            ),
                          ),
                        );
                        if (!context.mounted || raw == null) return;
                        final found = await store.lookupRecipient(raw);
                        if (!context.mounted || found == null) return;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TransferFormScreen(
                              initialVerifiedRecipient: found,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SecondaryButton(
                      height: 40,
                      label: context.tr('receive_qr_short'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ReceiveQrScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      height: 40,
                      label: context.tr('bills_ccp_title'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BillsScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SecondaryButton(
                      height: 40,
                      label: context.tr('phone_topup_title'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PhoneTopUpScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  if (_tab == 0) ...[
                    Text(context.tr('contacts'), style: AppText.footnoteSemibold),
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
