import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../../shared/widgets/payment_source_picker.dart';
import '../wallet/transaction_receipt_sheet.dart';

/// Algérie Télécom (ADSL / Fibre) bills and Algérie Poste CCP (20-digit RIP)
/// transfer screen reusing FinEase theme and components (Demo mock providers).
class BillsScreen extends StatefulWidget {
  final int initialTab; // 0: Algérie Télécom, 1: CCP RIP

  const BillsScreen({super.key, this.initialTab = 0});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  static const _uuid = Uuid();

  late int _tab = widget.initialTab;
  TelecomServiceType _serviceType = TelecomServiceType.fibre;
  final _lineCtrl = TextEditingController();
  final _ripCtrl = TextEditingController();
  final _ccpAmountCtrl = TextEditingController();
  final _ccpNoteCtrl = TextEditingController();

  TelecomSubscriberInfo? _fetchedBill;
  CcpAccountInfo? _verifiedCcp;
  String? _selectedCardId;
  String? _error;
  bool _busy = false;
  bool _simulateFailure = false;
  String _idempotencyKey = _uuid.v4();

  @override
  void dispose() {
    _lineCtrl.dispose();
    _ripCtrl.dispose();
    _ccpAmountCtrl.dispose();
    _ccpNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchBill(AppStore store) async {
    setState(() {
      _error = null;
      _busy = true;
    });
    final bill = await store.fetchTelecomBill(
      serviceType: _serviceType,
      lineNumber: _lineCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _fetchedBill = bill;
      _error = bill == null ? context.tr('bills_invalid_line') : null;
    });
  }

  Future<void> _verifyRip(AppStore store) async {
    setState(() {
      _error = null;
      _busy = true;
    });
    final info = await store.lookupCcpRip(_ripCtrl.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _verifiedCcp = info;
      _error = info == null ? context.tr('bills_invalid_rip') : null;
    });
  }

  Future<void> _payBill(AppStore store) async {
    final bill = _fetchedBill;
    if (bill == null || _busy) return;
    final dzd = Currency.byCode('DZD');
    final dzdBal = store.balancesCentimes['DZD'] ?? 0;
    if (bill.amountCentimes > dzdBal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('bills_insufficient_dzd'))),
      );
      return;
    }

    final sourceLabel = PaymentSourcePicker.describeSource(
      context,
      store,
      _selectedCardId,
    );
    final confirmed = await _showReviewSheet(
      title: context.tr('bills_telecom_tab'),
      rows: [
        (context.tr('bills_subscriber'), bill.subscriberName),
        (context.tr('bills_plan'), bill.planName),
        (context.tr('bills_line_label'), bill.lineNumber),
        (context.tr('payment_source_title'), sourceLabel),
        (context.tr('bills_amount_due'), Money.format(bill.amountCentimes, dzd)),
      ],
    );
    if (!confirmed || !mounted) return;

    final pinOk = await _authorizePin(store, context.tr('bills_telecom_tab'));
    if (!pinOk || !mounted) return;

    setState(() => _busy = true);
    final res = await store.payTelecomBill(
      bill: bill,
      paymentSourceLabel: _selectedCardId != null ? sourceLabel : null,
      idempotencyKey: _idempotencyKey,
      simulateProviderFailure: _simulateFailure,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _idempotencyKey = _uuid.v4();
    });

    if (res.refunded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('bills_refunded_msg'))),
      );
      return;
    }
    if (res.success && res.transaction != null) {
      showTransactionReceiptSheet(
        context,
        res.transaction!,
        isDemoLedger: store.isDemoLedger,
      );
    }
  }

  Future<void> _sendCcp(AppStore store) async {
    final ccp = _verifiedCcp;
    final amountCentimes = Money.parseToCentimes(_ccpAmountCtrl.text) ?? 0;
    if (ccp == null || amountCentimes <= 0 || _busy) return;
    final dzd = Currency.byCode('DZD');
    final dzdBal = store.balancesCentimes['DZD'] ?? 0;
    if (amountCentimes > dzdBal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('bills_insufficient_dzd'))),
      );
      return;
    }

    final sourceLabel = PaymentSourcePicker.describeSource(
      context,
      store,
      _selectedCardId,
    );
    final confirmed = await _showReviewSheet(
      title: context.tr('bills_ccp_tab'),
      rows: [
        (context.tr('bills_ccp_holder'), ccp.holderName),
        ('RIP', ccp.rip20),
        (context.tr('payment_source_title'), sourceLabel),
        (context.tr('bills_amount_due'), Money.format(amountCentimes, dzd)),
        if (_ccpNoteCtrl.text.trim().isNotEmpty)
          (context.tr('receipt_note'), _ccpNoteCtrl.text.trim()),
      ],
    );
    if (!confirmed || !mounted) return;

    final pinOk = await _authorizePin(store, context.tr('bills_ccp_tab'));
    if (!pinOk || !mounted) return;

    setState(() => _busy = true);
    final res = await store.sendCcpTransfer(
      recipient: ccp,
      amountCentimes: amountCentimes,
      note: _ccpNoteCtrl.text,
      paymentSourceLabel: _selectedCardId != null ? sourceLabel : null,
      idempotencyKey: _idempotencyKey,
      simulateProviderFailure: _simulateFailure,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _idempotencyKey = _uuid.v4();
    });

    if (res.refunded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('bills_refunded_msg'))),
      );
      return;
    }
    if (res.success && res.transaction != null) {
      showTransactionReceiptSheet(
        context,
        res.transaction!,
        isDemoLedger: store.isDemoLedger,
      );
    }
  }

  Future<bool> _showReviewSheet({
    required String title,
    required List<(String, String)> rows,
  }) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.title2),
              const SizedBox(height: 14),
              ...rows.map(
                (r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text(r.$1, style: AppText.footnote),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          r.$2,
                          style: AppText.footnoteSemibold,
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: context.tr('confirm_authorize'),
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    return res == true;
  }

  Future<bool> _authorizePin(AppStore store, String title) {
    return showPasscodeVerificationSheet(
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
      title: title,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final dzd = Currency.byCode('DZD');
    final dzdBalance = store.balancesCentimes['DZD'] ?? 0;
    final ccpAmt = Money.parseToCentimes(_ccpAmountCtrl.text) ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('bills_ccp_title'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  FinEaseSegmentedPicker(
                    options: [
                      context.tr('bills_telecom_tab'),
                      context.tr('bills_ccp_tab'),
                    ],
                    selectedIndex: _tab,
                    onChanged: (i) => setState(() {
                      _tab = i;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 14),

                  // DZD Balance summary card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${context.tr('balance')} (DZD)',
                            style: AppText.footnote,
                          ),
                        ),
                        Text(
                          Money.format(dzdBalance, dzd),
                          style: AppText.heading,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_tab == 0) ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(context.tr('bills_fibre')),
                          selected: _serviceType == TelecomServiceType.fibre,
                          selectedColor: AppColors.primaryLight,
                          onSelected: (_) => setState(() {
                            _serviceType = TelecomServiceType.fibre;
                            _fetchedBill = null;
                          }),
                        ),
                        ChoiceChip(
                          label: Text(context.tr('bills_adsl')),
                          selected: _serviceType == TelecomServiceType.adsl,
                          selectedColor: AppColors.primaryLight,
                          onSelected: (_) => setState(() {
                            _serviceType = TelecomServiceType.adsl;
                            _fetchedBill = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FinEaseInput(
                      label: context.tr('bills_line_label'),
                      hint: context.tr('bills_line_hint'),
                      controller: _lineCtrl,
                      keyboardType: TextInputType.phone,
                      errorText: _error,
                      onChanged: (_) => setState(() {
                        _fetchedBill = null;
                        _error = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      height: 44,
                      label: context.tr('bills_fetch'),
                      onPressed: _busy ? null : () => _fetchBill(store),
                    ),
                    if (_fetchedBill != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primary),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _fetchedBill!.subscriberName,
                              style: AppText.heading,
                            ),
                            const SizedBox(height: 4),
                            Text(_fetchedBill!.planName, style: AppText.caption1),
                            const Divider(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    context.tr('bills_amount_due'),
                                    style: AppText.footnote,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: Text(
                                      Money.format(
                                        _fetchedBill!.amountCentimes,
                                        dzd,
                                      ),
                                      style: AppText.title2.copyWith(
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ] else ...[
                    FinEaseInput(
                      label: context.tr('bills_ccp_rip_label'),
                      hint: context.tr('bills_ccp_rip_hint'),
                      controller: _ripCtrl,
                      keyboardType: TextInputType.number,
                      errorText: _error,
                      onChanged: (_) => setState(() {
                        _verifiedCcp = null;
                        _error = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      height: 44,
                      label: context.tr('bills_verify_rip'),
                      onPressed: _busy ? null : () => _verifyRip(store),
                    ),
                    if (_verifiedCcp != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr('bills_ccp_holder'),
                                    style: AppText.caption1.copyWith(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    _verifiedCcp!.holderName,
                                    style: AppText.heading,
                                  ),
                                  Text(
                                    '${_verifiedCcp!.wilaya} • ${_verifiedCcp!.rip20}',
                                    style: AppText.caption1,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      FinEaseInput(
                        label: '${context.tr('bills_amount_due')} (DZD)',
                        hint: '2000',
                        controller: _ccpAmountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 10),
                      FinEaseInput(
                        label: context.tr('note_optional'),
                        hint: 'CCP transfer',
                        controller: _ccpNoteCtrl,
                      ),
                    ],
                  ],

                  const SizedBox(height: 14),
                  const SizedBox(height: 14),
                  PaymentSourcePicker(
                    store: store,
                    selectedCardId: _selectedCardId,
                    onChanged: (id) => setState(() => _selectedCardId = id),
                  ),
                  const SizedBox(height: 14),
                  Material(
                    color: AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.stroke),
                    ),
                    child: SwitchListTile.adaptive(
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        context.tr('bills_demo_fail_toggle'),
                        style: AppText.caption1.copyWith(
                          color: AppColors.heading,
                        ),
                      ),
                      value: _simulateFailure,
                      onChanged: (v) => setState(() => _simulateFailure = v),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: _tab == 0
                    ? context.tr('bills_pay_now')
                    : context.tr('bills_ccp_send'),
                onPressed: _tab == 0
                    ? (_fetchedBill != null && !_busy
                        ? () => _payBill(store)
                        : null)
                    : (_verifiedCcp != null && ccpAmt > 0 && !_busy
                        ? () => _sendCcp(store)
                        : null),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
