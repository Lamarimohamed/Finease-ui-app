import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/algerian_banks_config.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Links an external Edahabia (CCP), CIB (Algerian bank), or Visa card via
/// mock tokenization + OTP.
///
/// SECURITY & BRAND RULES:
/// - Never stores full card numbers or CVV; only an opaque token, last 4,
///   expiry, network type, bank name, and optional nickname are persisted.
/// - Card types and bank names are rendered as text with generic Material icons
///   — NO Algérie Poste, BaridiMob, Visa, or bank logos.
class LinkCardScreen extends StatefulWidget {
  final CardNetwork initialNetwork;

  const LinkCardScreen({
    super.key,
    this.initialNetwork = CardNetwork.edahabia,
  });

  @override
  State<LinkCardScreen> createState() => _LinkCardScreenState();
}

class _LinkCardScreenState extends State<LinkCardScreen> {
  late CardNetwork _network;
  AlgerianBanksConfig? _banksDir;
  AlgerianBank? _selectedBank;
  final _bankSearchCtrl = TextEditingController();
  final _numberCtrl = TextEditingController();
  final _expiryCtrl = TextEditingController(text: '12/28');
  final _nicknameCtrl = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _network = widget.initialNetwork == CardNetwork.finease
        ? CardNetwork.edahabia
        : widget.initialNetwork;
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    final dir = await AlgerianBanksConfig.load();
    if (!mounted) return;
    setState(() {
      _banksDir = dir;
      if (dir.banks.isNotEmpty) {
        _selectedBank = dir.banks.first;
      }
    });
  }

  @override
  void dispose() {
    _bankSearchCtrl.dispose();
    _numberCtrl.dispose();
    _expiryCtrl.dispose();
    _nicknameCtrl.dispose();
    super.dispose();
  }

  String _resolvedBankName(BuildContext context) {
    if (_network == CardNetwork.edahabia) {
      return 'Algérie Poste (CCP)';
    }
    if (_network == CardNetwork.visa) {
      return _selectedBank != null
          ? '${_selectedBank!.code} — ${_selectedBank!.nameEn}'
          : 'International Visa Issuer (Demo)';
    }
    return _selectedBank != null
        ? '${_selectedBank!.code} — ${_selectedBank!.nameEn}'
        : 'BEA — Banque Extérieure d\'Algérie';
  }

  Future<void> _startLinkFlow() async {
    final digits = _numberCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 4 && (digits.length < 16 || digits.length > 19)) {
      setState(() => _error = context.tr('card_last4_or_pan_hint'));
      return;
    }
    final expiry = _expiryCtrl.text.trim();
    if (!MockCardTokenizationService.isValidExpiry(expiry)) {
      setState(() => _error = '${context.tr('card_expiry_label')} (MM/YY)');
      return;
    }
    setState(() {
      _error = null;
      _submitting = true;
    });

    final store = context.read<AppStore>();
    final challenge = await store.requestCardLinkOtp();
    if (!mounted) return;
    setState(() => _submitting = false);
    if (challenge == null) return;

    final otpCtrl = TextEditingController();
    final bankName = _resolvedBankName(context);

    final linkedCard = await showModalBottomSheet<PaymentCard>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          String? sheetError;
          return SafeArea(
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
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('dep_otp_sheet_title'),
                              style: AppText.heading,
                            ),
                            Text(
                              '${_network.name.toUpperCase()} • $bankName',
                              style: AppText.caption1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${context.tr('otp_demo_hint')}: ${challenge.demoCode}',
                      style: AppText.footnoteSemibold.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FinEaseInput(
                    label: context.tr('otp_code_label'),
                    hint: '000000',
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    errorText: sheetError,
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: context.tr('continue'),
                    onPressed: () async {
                      final res = await store.linkExternalCard(
                        network: _network,
                        bankName: bankName,
                        rawNumberOrLast4: _numberCtrl.text,
                        expiry: expiry,
                        nickname: _nicknameCtrl.text,
                        challengeId: challenge.challengeId,
                        otpCode: otpCtrl.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      if (!res.success || res.card == null) {
                        setSheetState(
                          () => sheetError =
                              res.errorCode ?? context.tr('otp_invalid'),
                        );
                        return;
                      }
                      Navigator.of(ctx).pop(res.card);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    otpCtrl.dispose();

    if (linkedCard != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('card_linked_success'))),
      );
      Navigator.of(context).pop(linkedCard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final banks = (_banksDir?.banks ?? const <AlgerianBank>[])
        .where((b) => b.matchesQuery(_bankSearchCtrl.text))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(title: context.tr('card_link_title')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Demo security notice
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.tr('card_tokenize_notice'),
                            style: AppText.caption1.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Card Type Selector (text labels + generic icons, no logos)
                  Text(
                    context.tr('card_type_label'),
                    style: AppText.footnoteSemibold,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _NetworkChip(
                          icon: Icons.account_balance_wallet_outlined,
                          label: context.tr('card_type_edahabia'),
                          selected: _network == CardNetwork.edahabia,
                          onTap: () => setState(
                            () => _network = CardNetwork.edahabia,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _NetworkChip(
                          icon: Icons.account_balance_outlined,
                          label: context.tr('card_type_cib'),
                          selected: _network == CardNetwork.cib,
                          onTap: () => setState(
                            () => _network = CardNetwork.cib,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _NetworkChip(
                          icon: Icons.credit_card_rounded,
                          label: context.tr('card_type_visa'),
                          selected: _network == CardNetwork.visa,
                          onTap: () => setState(
                            () => _network = CardNetwork.visa,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Bank / Institution Picker
                  Text(
                    context.tr('card_bank_label'),
                    style: AppText.footnoteSemibold,
                  ),
                  const SizedBox(height: 8),
                  if (_network == CardNetwork.edahabia)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primary),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.account_balance_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('card_algerie_poste_ccp'),
                                  style: AppText.subheadingSemibold,
                                ),
                                Text(
                                  'EDAHABIA • Demo',
                                  style: AppText.caption1,
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    FinEaseInput(
                      label: context.tr('dep_select_bank'),
                      hint: context.tr('dep_search_bank'),
                      controller: _bankSearchCtrl,
                      prefix: const Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: AppColors.body,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: banks.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final b = banks[i];
                          final selected = _selectedBank?.id == b.id;
                          return ListTile(
                            dense: true,
                            leading: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.account_balance_outlined,
                                size: 17,
                                color: selected
                                    ? AppColors.white
                                    : AppColors.primary,
                              ),
                            ),
                            title: Text(
                              '${b.code} — ${b.localizedName(isAr)}',
                              style: AppText.footnoteSemibold,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primary,
                                    size: 18,
                                  )
                                : null,
                            onTap: () => setState(() => _selectedBank = b),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Card details (tokenized only — PAN/CVV discarded)
                  FinEaseInput(
                    label: context.tr('card_last4_or_pan_label'),
                    hint: context.tr('card_last4_or_pan_hint'),
                    controller: _numberCtrl,
                    keyboardType: TextInputType.number,
                    prefix: const Icon(
                      Icons.credit_card_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    errorText: _error,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FinEaseInput(
                          label: context.tr('card_expiry_label'),
                          hint: context.tr('card_expiry_hint'),
                          controller: _expiryCtrl,
                          keyboardType: TextInputType.datetime,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FinEaseInput(
                          label: context.tr('card_nickname_label'),
                          hint: context.tr('card_nickname_hint'),
                          controller: _nicknameCtrl,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  PrimaryButton(
                    label: context.tr('card_link_cta'),
                    loading: _submitting,
                    leading: const Icon(
                      Icons.add_card_rounded,
                      size: 18,
                      color: AppColors.white,
                    ),
                    onPressed: _startLinkFlow,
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

class _NetworkChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NetworkChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.stroke,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.white : AppColors.primary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppText.caption1.copyWith(
                  color: selected ? AppColors.white : AppColors.heading,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
