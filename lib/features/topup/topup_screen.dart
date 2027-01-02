import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/algerian_banks_config.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Top-Up / Deposit screen preserving the Figma layout (`83:3808`) while
/// replacing US banks with Algerian deposit channels:
/// 0. Linked Edahabia / CIB card (Demo payment page with OTP; never stores PAN/CVV)
/// 1. Algerian bank transfer (12 banks from `assets/config/algerian_banks.json`,
///    searchable picker, demo 20-digit RIB + unique ref + receipt upload + demo admin review)
/// 2. BaridiMob transfer (demo 20-digit RIP + unique ref + receipt upload + demo admin review)
class TopUpScreen extends StatefulWidget {
  const TopUpScreen({super.key});

  @override
  State<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends State<TopUpScreen> {
  static const _uuid = Uuid();
  static const _quickAmounts = [500, 1000, 2500, 5000];

  final _amountCtrl = TextEditingController(text: '2500');
  int _methodIndex = 0; // 0: Linked card (OTP), 1: Algerian bank, 2: BaridiMob
  AlgerianBanksConfig? _banksConfig;
  AlgerianBank? _selectedBank;
  String? _selectedCardLabel;
  PickedMedia? _receipt;
  late String _reference;
  bool _processing = false;
  String _idempotencyKey = _uuid.v4();

  @override
  void initState() {
    super.initState();
    _reference = context.read<AppStore>().generateDepositReference();
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    try {
      final cfg = await AlgerianBanksConfig.load();
      if (!mounted) return;
      setState(() {
        _banksConfig = cfg;
        _selectedBank ??= cfg.banks.isNotEmpty ? cfg.banks.first : null;
      });
    } catch (_) {
      // Handled gracefully if asset bundle unavailable
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _amountCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  Future<void> _pickBank(BuildContext context) async {
    final banks = _banksConfig?.banks ?? const [];
    if (banks.isEmpty) return;
    final isAr = context.isArabic;

    final chosen = await showModalBottomSheet<AlgerianBank>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _BankSearchSheet(banks: banks, isArabic: isAr),
    );
    if (chosen != null && mounted) {
      setState(() {
        _selectedBank = chosen;
        _reference = context.read<AppStore>().generateDepositReference();
      });
    }
  }

  Future<void> _pickReceipt(AppStore store) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.tr('dep_upload_receipt'), style: AppText.title2),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: AppColors.primary,
                ),
                title: Text(ctx.tr('kyc_take_photo'), style: AppText.subheadingSemibold),
                onTap: () => Navigator.of(ctx).pop('camera'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                ),
                title: Text(ctx.tr('kyc_choose_gallery'), style: AppText.subheadingSemibold),
                onTap: () => Navigator.of(ctx).pop('gallery'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.bolt_rounded, color: AppColors.primary),
                title: Text(ctx.tr('kyc_use_demo_sample'), style: AppText.subheadingSemibold),
                onTap: () => Navigator.of(ctx).pop('demo'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'demo') {
      setState(() {
        _receipt = PickedMedia(
          path: 'demo://receipt_$_reference.jpg',
          name: 'receipt_$_reference.jpg (Demo)',
          isDemoSample: true,
        );
      });
      return;
    }
    final picked = await store.mediaPicker.pickImage(
      source: choice == 'camera' ? MediaSource.camera : MediaSource.gallery,
    );
    if (picked != null && mounted) {
      setState(() => _receipt = picked);
    }
  }

  Future<void> _submitCardOtp(AppStore store, String cardLabel) async {
    final amountCentimes = _amountCentimes;
    if (_processing || amountCentimes <= 0) return;

    final challenge = await store.requestCardDepositOtp();
    if (!mounted || challenge == null) return;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _CardOtpPaymentSheet(
        cardLabel: cardLabel,
        amountFormatted: Money.format(amountCentimes, store.currencyObj),
        challenge: challenge,
        onVerifyOtp: (code) async {
          final res = await store.confirmCardOtpDeposit(
            cardLabel: cardLabel,
            amountCentimes: amountCentimes,
            currency: store.selectedCurrency,
            challengeId: challenge.challengeId,
            otpCode: code,
            idempotencyKey: _idempotencyKey,
          );
          if (res.success) {
            _idempotencyKey = _uuid.v4();
            return null;
          }
          return res.errorCode ?? 'otp_invalid';
        },
      ),
    );
    if (ok != true || !mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: AppColors.primary,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text(context.tr('tx_processed'), style: AppText.title2),
            const SizedBox(height: 6),
            Text(
              Money.format(amountCentimes, store.currencyObj, signed: true),
              style: AppText.heading.copyWith(color: AppColors.primary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: context.tr('back_to_home'),
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitManualDeposit(AppStore store) async {
    final amountCentimes = _amountCentimes;
    if (_processing || amountCentimes <= 0 || _receipt == null) return;

    final isBaridiMob = _methodIndex == 2;
    final destAccount = isBaridiMob
        ? (_banksConfig?.baridiMobDemoRip ?? '00799999004512893401')
        : (_selectedBank?.demoRib20 ?? '00200012120000123456');
    final providerName = isBaridiMob
        ? 'BaridiMob (Demo)'
        : '${_selectedBank?.code ?? 'BEA'} (Demo)';

    setState(() => _processing = true);
    await store.submitManualDeposit(
      method: isBaridiMob ? DepositMethod.baridiMob : DepositMethod.algerianBank,
      providerName: providerName,
      destinationAccount20: destAccount,
      reference: _reference,
      amountCentimes: amountCentimes,
      currency: store.selectedCurrency,
      receiptPath: _receipt!.path,
    );
    if (!mounted) return;
    setState(() {
      _processing = false;
      _receipt = null;
      _reference = store.generateDepositReference();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('dep_status_pending'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cur = store.currencyObj;
    final isAr = context.isArabic;

    final defaultId = store.defaultPaymentCard?.id;
    final orderedCards = [...store.usablePaymentCards]
      ..sort((a, b) {
        if (a.id == defaultId) return -1;
        if (b.id == defaultId) return 1;
        return 0;
      });
    final cardOptions = <String>[
      ...orderedCards.map((c) {
        final star = c.id == defaultId ? ' ★' : '';
        return '${c.displayName} •••• ${c.safeLast4}$star';
      }),
      'Edahabia (Demo) •••• 6011',
      'CIB (Demo) •••• 8842',
    ];
    final activeCardLabel =
        cardOptions.contains(_selectedCardLabel) ? _selectedCardLabel! : cardOptions.first;

    final bankName = _selectedBank?.localizedName(isAr) ??
        'BEA (Banque Extérieure d\'Algérie)';
    final demoRib = _selectedBank?.demoRib20 ?? '00200012120000123456';
    final demoRip = _banksConfig?.baridiMobDemoRip ?? '00799999004512893401';

    final canSubmit = !_processing &&
        _amountCentimes > 0 &&
        (_methodIndex == 0 || _receipt != null);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(title: context.tr('top_up_account')),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Amount box (unchanged Figma layout)
                    Container(
                      padding: const EdgeInsets.all(16),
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
                              Text(context.tr('amount_to_add'),
                                  style: AppText.caption1),
                              Row(
                                children: [
                                  CurrencyFlag(currency: cur),
                                  const SizedBox(width: 6),
                                  Text(cur.code, style: AppText.footnoteSemibold),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(cur.symbol, style: AppText.display),
                              const SizedBox(width: 4),
                              Expanded(
                                child: TextField(
                                  controller: _amountCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  style: AppText.display,
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    hintText: '0.00',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _quickAmounts.map((q) {
                              final selected = _amountCentimes == q * 100;
                              return ChoiceChip(
                                label: Text('${cur.symbol}$q'),
                                selected: selected,
                                selectedColor: AppColors.primaryLight,
                                labelStyle: AppText.footnoteSemibold.copyWith(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.heading,
                                ),
                                side: BorderSide(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.stroke,
                                ),
                                onSelected: (_) => setState(
                                  () => _amountCtrl.text = '$q',
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    Text(context.tr('choose_topup_method'),
                        style: AppText.footnoteSemibold),
                    const SizedBox(height: 10),

                    _MethodTile(
                      icon: Icons.credit_card_rounded,
                      title: context.tr('dep_card_title'),
                      subtitle: context.tr('dep_card_sub'),
                      selected: _methodIndex == 0,
                      onTap: () => setState(() => _methodIndex = 0),
                    ),
                    const SizedBox(height: 8),
                    _MethodTile(
                      icon: Icons.account_balance_outlined,
                      title: context.tr('dep_bank_title'),
                      subtitle: '$bankName • Demo',
                      selected: _methodIndex == 1,
                      onTap: () => setState(() => _methodIndex = 1),
                    ),
                    const SizedBox(height: 8),
                    _MethodTile(
                      icon: Icons.receipt_long_rounded,
                      title: context.tr('dep_baridimob_title'),
                      subtitle: context.tr('dep_baridimob_sub'),
                      selected: _methodIndex == 2,
                      onTap: () => setState(() => _methodIndex = 2),
                    ),

                    const SizedBox(height: 16),

                    if (_methodIndex == 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: activeCardLabel,
                            isExpanded: true,
                            items: cardOptions
                                .map((lbl) => DropdownMenuItem(
                                      value: lbl,
                                      child: Text(
                                        lbl,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _selectedCardLabel = v);
                              }
                            },
                          ),
                        ),
                      ),
                    ] else ...[
                      if (_methodIndex == 1) ...[
                        Material(
                          color: AppColors.white,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: AppColors.stroke),
                          ),
                          child: ListTile(
                            leading: const Icon(
                              Icons.account_balance_outlined,
                              color: AppColors.primary,
                            ),
                            title: Text(
                              bankName,
                              style: AppText.subheadingSemibold,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              context.tr('dep_select_bank'),
                              style: AppText.caption1,
                            ),
                            trailing: const Icon(Icons.search_rounded),
                            onTap: () => _pickBank(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _CopyRow(
                              label: _methodIndex == 1
                                  ? context.tr('dep_demo_rib')
                                  : context.tr('dep_demo_rip'),
                              value: _methodIndex == 1 ? demoRib : demoRip,
                            ),
                            _CopyRow(
                              label: context.tr('dep_unique_ref'),
                              value: _reference,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.tr('dep_demo_notice'),
                              style: AppText.caption1
                                  .copyWith(fontWeight: FontWeight.w400),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Material(
                        color: AppColors.white,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: _receipt != null
                                ? AppColors.primary
                                : AppColors.stroke,
                          ),
                        ),
                        child: ListTile(
                          leading: Icon(
                            _receipt != null
                                ? Icons.check_circle_rounded
                                : Icons.upload_file_outlined,
                            color: _receipt != null
                                ? AppColors.success
                                : AppColors.primary,
                          ),
                          title: Text(
                            _receipt != null
                                ? context.tr('dep_receipt_uploaded')
                                : context.tr('dep_upload_receipt'),
                            style: AppText.subheadingSemibold,
                          ),
                          subtitle: _receipt != null
                              ? Text(
                                  _receipt!.name,
                                  style: AppText.caption1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : null,
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _pickReceipt(store),
                        ),
                      ),
                    ],

                    if (store.depositRequests.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        context.tr('dep_pending_title'),
                        style: AppText.footnoteSemibold,
                      ),
                      const SizedBox(height: 8),
                      ...store.depositRequests.take(5).map((dep) {
                        final depCur = Currency.byCode(dep.currency);
                        final statusKey = dep.status == DepositStatus.approved
                            ? 'dep_status_approved'
                            : dep.status == DepositStatus.rejected
                                ? 'dep_status_rejected'
                                : 'dep_status_pending';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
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
                                  Expanded(
                                    child: Text(
                                      '${dep.providerName} • ${Money.format(dep.amountCentimes, depCur)}',
                                      style: AppText.subheadingSemibold,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.tr(statusKey),
                                    style: AppText.caption1.copyWith(
                                      color: dep.status == DepositStatus.approved
                                          ? AppColors.success
                                          : dep.status == DepositStatus.rejected
                                              ? AppColors.error
                                              : AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${context.tr('dep_unique_ref')}: ${dep.reference}',
                                style: AppText.caption1,
                              ),
                              if (dep.status == DepositStatus.pending) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: PrimaryButton(
                                        height: 36,
                                        label: context.tr('dep_approve_admin'),
                                        onPressed: () => store.reviewDepositDemo(
                                          depositId: dep.id,
                                          approve: true,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: SecondaryButton(
                                        height: 36,
                                        label: context.tr('dep_reject_admin'),
                                        borderColor: AppColors.error,
                                        textColor: AppColors.error,
                                        onPressed: () => store.reviewDepositDemo(
                                          depositId: dep.id,
                                          approve: false,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: _methodIndex == 0
                    ? context.tr('dep_pay_with_otp')
                    : context.tr('dep_submit_pending'),
                loading: _processing,
                onPressed: canSubmit
                    ? () => _methodIndex == 0
                        ? _submitCardOtp(store, activeCardLabel)
                        : _submitManualDeposit(store)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BankSearchSheet extends StatefulWidget {
  final List<AlgerianBank> banks;
  final bool isArabic;

  const _BankSearchSheet({required this.banks, required this.isArabic});

  @override
  State<_BankSearchSheet> createState() => _BankSearchSheetState();
}

class _BankSearchSheetState extends State<_BankSearchSheet> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.banks
        .where((b) => b.matchesQuery(_searchCtrl.text))
        .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: 460,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('dep_select_bank'), style: AppText.title2),
              const SizedBox(height: 10),
              FinEaseInput(
                label: context.tr('dep_bank_title'),
                hint: context.tr('dep_search_bank'),
                controller: _searchCtrl,
                prefix: const Icon(Icons.search_rounded, size: 20),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final bank = filtered[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.account_balance_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        bank.localizedName(widget.isArabic),
                        style: AppText.subheadingSemibold,
                      ),
                      subtitle: Text(
                        '${bank.code} • Demo',
                        style: AppText.caption1,
                      ),
                      onTap: () => Navigator.of(context).pop(bank),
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
}

class _CardOtpPaymentSheet extends StatefulWidget {
  final String cardLabel;
  final String amountFormatted;
  final OtpChallenge challenge;
  final Future<String?> Function(String code) onVerifyOtp;

  const _CardOtpPaymentSheet({
    required this.cardLabel,
    required this.amountFormatted,
    required this.challenge,
    required this.onVerifyOtp,
  });

  @override
  State<_CardOtpPaymentSheet> createState() => _CardOtpPaymentSheetState();
}

class _CardOtpPaymentSheetState extends State<_CardOtpPaymentSheet> {
  final _otpCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy || _otpCtrl.text.trim().length != 6) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await widget.onVerifyOtp(_otpCtrl.text.trim());
    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = context.tr('otp_invalid_err');
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('dep_otp_sheet_title'), style: AppText.title2),
            const SizedBox(height: 6),
            Text(
              '${widget.cardLabel} • ${widget.amountFormatted}',
              style: AppText.footnote,
            ),
            if (widget.challenge.demoCode != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${context.tr('demo_otp_banner')} ${widget.challenge.demoCode}',
                  style: AppText.caption1.copyWith(color: AppColors.heading),
                ),
              ),
            ],
            const SizedBox(height: 12),
            FinEaseInput(
              label: context.tr('otp_code'),
              hint: '000000',
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              errorText: _error,
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: context.tr('confirm_authorize'),
              loading: _busy,
              onPressed: _otpCtrl.text.trim().length == 6 ? _confirm : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _MethodTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.stroke,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryLight : AppColors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: selected ? AppColors.primary : AppColors.heading,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.subheadingSemibold),
                  Text(
                    subtitle,
                    style: AppText.caption1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _CopyRow extends StatelessWidget {
  final String label;
  final String value;
  const _CopyRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.footnote)),
          const SizedBox(width: 8),
          Flexible(
            child: InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$label copied')),
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      style: AppText.footnoteSemibold,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.copy, size: 14, color: AppColors.primary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
