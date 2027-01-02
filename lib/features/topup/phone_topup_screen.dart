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

/// Algerian prepaid mobile top-up screen (Mobilis 06, Djezzy 07, Ooredoo 05)
/// reusing FinEase widgets (Demo mock provider with automatic refund on failure).
class PhoneTopUpScreen extends StatefulWidget {
  const PhoneTopUpScreen({super.key});

  @override
  State<PhoneTopUpScreen> createState() => _PhoneTopUpScreenState();
}

class _PhoneTopUpScreenState extends State<PhoneTopUpScreen> {
  static const _uuid = Uuid();
  static const _presetDzd = [200, 500, 1000, 2000, 5000];

  final _phoneCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '500');
  String? _selectedCardId;
  bool _simulateFailure = false;
  bool _busy = false;
  String _idempotencyKey = _uuid.v4();

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  MobileOperator? get _operator =>
      PhoneTopUpService.detectOperator(_phoneCtrl.text);

  bool get _phoneValid => PhoneTopUpService.isValidMobile(_phoneCtrl.text);

  int get _amountCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  Future<void> _submit(AppStore store) async {
    final op = _operator;
    final amt = _amountCentimes;
    if (op == null || !_phoneValid || amt <= 0 || _busy) return;

    final dzd = Currency.byCode('DZD');
    final dzdBal = store.balancesCentimes['DZD'] ?? 0;
    if (amt > dzdBal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('bills_insufficient_dzd'))),
      );
      return;
    }

    final localPhone = PhoneTopUpService.normalizeLocalMobile(_phoneCtrl.text);
    final sourceLabel = PaymentSourcePicker.describeSource(
      context,
      store,
      _selectedCardId,
    );

    // Review sheet
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('phone_topup_title'), style: AppText.title2),
              const SizedBox(height: 14),
              _ReviewLine(context.tr('phone_topup_operator'), '${op.displayName} (Demo)'),
              _ReviewLine(context.tr('phone_number'), localPhone),
              _ReviewLine(context.tr('payment_source_title'), sourceLabel),
              _ReviewLine(context.tr('phone_topup_amount'), Money.format(amt, dzd)),
              _ReviewLine('Fee', context.tr('free_fee')),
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

    // 6-digit PIN / biometrics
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
      title: context.tr('phone_topup_title'),
    );
    if (!pinOk || !mounted) return;

    setState(() => _busy = true);
    final res = await store.executePhoneTopUp(
      rawPhone: localPhone,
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
    final dzd = Currency.byCode('DZD');
    final dzdBalance = store.balancesCentimes['DZD'] ?? 0;
    final op = _operator;
    final canProceed = !_busy && _phoneValid && _amountCentimes > 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('phone_topup_title'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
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
                  FinEaseInput(
                    label: context.tr('phone_topup_mobile_label'),
                    hint: context.tr('phone_topup_mobile_hint'),
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    prefix: const Icon(
                      Icons.smartphone_rounded,
                      color: AppColors.heading,
                      size: 20,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: op != null ? AppColors.primaryLight : AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: op != null ? AppColors.primary : AppColors.stroke,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cell_tower_rounded,
                          color: op != null ? AppColors.primary : AppColors.body,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            op != null
                                ? '${context.tr('phone_topup_operator')}: ${op.displayName} (${op.prefixHint}) • Demo'
                                : context.tr('phone_topup_unknown_op'),
                            style: AppText.caption1.copyWith(
                              color: op != null
                                  ? AppColors.heading
                                  : AppColors.body,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FinEaseInput(
                    label: context.tr('phone_topup_amount'),
                    hint: '500',
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _presetDzd.map((dzdMajor) {
                      final selected = _amountCentimes == dzdMajor * 100;
                      return ChoiceChip(
                        label: Text('$dzdMajor DZD'),
                        selected: selected,
                        selectedColor: AppColors.primaryLight,
                        onSelected: (_) => setState(
                          () => _amountCtrl.text = '$dzdMajor',
                        ),
                      );
                    }).toList(),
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
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: context.tr('phone_topup_cta'),
                onPressed: canProceed ? () => _submit(store) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewLine extends StatelessWidget {
  final String label;
  final String value;
  const _ReviewLine(this.label, this.value);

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
