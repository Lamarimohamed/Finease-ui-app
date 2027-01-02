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
import 'demo_merchant_qr_screen.dart';
import 'qr_scanner_screen.dart';

/// Scan to Pay screen (Feature C):
/// - Scans static (user types amount) or dynamic (fixed amount) merchant QR codes
/// - Always displays verified merchant name & amount BEFORE confirming
/// - Supports Wallet or any saved card, 6-digit PIN, atomic receipt & auto-refund
class ScanToPayScreen extends StatefulWidget {
  final String? initialRawQr;

  const ScanToPayScreen({super.key, this.initialRawQr});

  @override
  State<ScanToPayScreen> createState() => _ScanToPayScreenState();
}

class _ScanToPayScreenState extends State<ScanToPayScreen> {
  static const _uuid = Uuid();

  FineaseQrPayload? _merchant;
  final _amountCtrl = TextEditingController();
  String? _selectedCardId;
  String? _error;
  bool _simulateFailure = false;
  bool _busy = false;
  String _idempotencyKey = _uuid.v4();

  static final _demoDynamicQr = const FineaseQrPayload(
    kind: 'merchant',
    identifier: 'MRC-DZ-1042',
    displayName: 'Café Casbah Algiers (Demo)',
    amountCentimes: 125000, // 1,250.00 DZD
    currency: 'DZD',
  ).encode();

  static final _demoStaticQr = const FineaseQrPayload(
    kind: 'merchant',
    identifier: 'MRC-DZ-2088',
    displayName: 'Marché El-Bahia Oran (Demo)',
    currency: 'DZD',
  ).encode();

  @override
  void initState() {
    super.initState();
    if (widget.initialRawQr != null) {
      _applyRawQr(widget.initialRawQr!);
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _applyRawQr(String raw) {
    final parsed = FineaseQrPayload.tryParse(raw);
    if (parsed == null || parsed.kind != 'merchant') {
      setState(() {
        _error = context.tr('stp_invalid_qr');
      });
      return;
    }
    setState(() {
      _merchant = parsed;
      _error = null;
      _idempotencyKey = _uuid.v4();
      if (parsed.isDynamic && parsed.amountCentimes != null) {
        _amountCtrl.text = Money.formatEditable(parsed.amountCentimes!);
      } else {
        _amountCtrl.clear();
      }
    });
  }

  Future<void> _openScanner() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrScannerScreen(
          title: context.tr('stp_title'),
          demoSamplePayload: _demoDynamicQr,
          demoSampleLabel: context.tr('stp_demo_dynamic_btn'),
        ),
      ),
    );
    if (raw != null && mounted) {
      _applyRawQr(raw);
    }
  }

  int get _effectiveAmountCentimes {
    final m = _merchant;
    if (m == null) return 0;
    if (m.isDynamic && m.amountCentimes != null) return m.amountCentimes!;
    return Money.parseToCentimes(_amountCtrl.text) ?? 0;
  }

  Future<void> _confirmAndPay(AppStore store) async {
    final m = _merchant;
    final amt = _effectiveAmountCentimes;
    if (m == null || amt <= 0 || _busy) return;

    final curCode = m.currency ?? 'DZD';
    final cur = Currency.byCode(curCode);
    final bal = store.balancesCentimes[curCode] ?? 0;
    if (amt > bal) {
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

    // Pre-confirmation review showing merchant name + amount BEFORE confirming
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('stp_confirm_title'), style: AppText.title2),
              const SizedBox(height: 14),
              _ReviewRow(context.tr('stp_merchant_label'), m.displayName),
              _ReviewRow(context.tr('stp_merchant_id'), m.identifier),
              _ReviewRow(
                context.tr('stp_qr_type'),
                m.isDynamic
                    ? context.tr('stp_dynamic_qr')
                    : context.tr('stp_static_qr'),
              ),
              _ReviewRow(context.tr('payment_source_title'), sourceLabel),
              _ReviewRow(context.tr('amount'), Money.format(amt, cur)),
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
    if (confirmed != true || !mounted) return;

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
      title: m.displayName,
    );
    if (!pinOk || !mounted) return;

    setState(() => _busy = true);
    final res = await store.payMerchantQr(
      merchantPayload: m,
      amountCentimes: amt,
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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final m = _merchant;
    final cur = Currency.byCode(m?.currency ?? 'DZD');
    final amt = _effectiveAmountCentimes;
    final canPay = !_busy && m != null && amt > 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('stp_title'),
              trailing: IconButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const DemoMerchantQrScreen(),
                  ),
                ),
                icon: const Icon(
                  Icons.storefront_rounded,
                  color: AppColors.primary,
                ),
                tooltip: context.tr('merchant_qr_title'),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Scanner & Demo quick triggers
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.qr_code_scanner_rounded,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.tr('stp_scan_prompt'),
                          style: AppText.footnote,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        PrimaryButton(
                          label: context.tr('stp_scan_cta'),
                          leading: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 18,
                            color: AppColors.white,
                          ),
                          onPressed: _openScanner,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: SecondaryButton(
                                height: 42,
                                label: context.tr('stp_dynamic_qr'),
                                leading: const Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                onPressed: () => _applyRawQr(_demoDynamicQr),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SecondaryButton(
                                height: 42,
                                label: context.tr('stp_static_qr'),
                                leading: const Icon(
                                  Icons.edit_note_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                onPressed: () => _applyRawQr(_demoStaticQr),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: AppText.caption1.copyWith(color: AppColors.error),
                    ),
                  ],

                  if (m != null) ...[
                    const SizedBox(height: 16),
                    // Verified Merchant Preview Card (shown BEFORE confirming)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.primary),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.storefront_rounded,
                              color: AppColors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.displayName,
                                  style: AppText.subheadingSemibold,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${m.identifier} • ${m.isDynamic ? context.tr('stp_dynamic_qr') : context.tr('stp_static_qr')}',
                                  style: AppText.caption1,
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.verified_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (m.isDynamic)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                context.tr('amount'),
                                style: AppText.footnote,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerEnd,
                                child: Text(
                                  Money.format(amt, cur),
                                  style: AppText.title2.copyWith(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      FinEaseInput(
                        label: '${context.tr('amount')} (${cur.code})',
                        hint: '1500',
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),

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
                ],
              ),
            ),
            if (m != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: PrimaryButton(
                  label: context.tr('stp_pay_cta'),
                  loading: _busy,
                  onPressed: canPay ? () => _confirmAndPay(store) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReviewRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: AppText.footnote),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: AppText.footnoteSemibold,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
