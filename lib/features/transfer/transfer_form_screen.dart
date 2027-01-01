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

/// Transfer Form screen faithfully matching Figma `Transfer screen 1` (`149:5681`).
class TransferFormScreen extends StatefulWidget {
  final Contact? initialContact;
  final bool initialOwnTransfer;

  const TransferFormScreen({
    super.key,
    this.initialContact,
    this.initialOwnTransfer = false,
  });

  @override
  State<TransferFormScreen> createState() => _TransferFormScreenState();
}

class _TransferFormScreenState extends State<TransferFormScreen> {
  static const _uuid = Uuid();

  late int _tab; // 0: Standard transfer, 1: Own transfer
  late final TextEditingController _nameCtrl;
  late final TextEditingController _accountCtrl;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _ownTargetCurrency = 'EUR';
  String _idempotencyKey = _uuid.v4();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialOwnTransfer ? 1 : 0;
    _nameCtrl = TextEditingController(text: widget.initialContact?.name ?? '');
    _accountCtrl =
        TextEditingController(text: widget.initialContact?.accountNumber ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _accountCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int get _amountCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  void _pickContact(AppStore store) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('contacts'), style: AppText.heading),
              const SizedBox(height: 12),
              ...store.contacts.map((c) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primaryLight,
                      child: Text(
                        c.initials,
                        style: AppText.footnoteSemibold
                            .copyWith(color: AppColors.primary),
                      ),
                    ),
                    title: Text(c.name, style: AppText.subheadingSemibold),
                    subtitle: Text(
                      '${c.bank ?? 'Finease Demo'} • ${c.accountNumber}',
                      style: AppText.caption1,
                    ),
                    onTap: () {
                      setState(() {
                        _nameCtrl.text = c.name;
                        _accountCtrl.text = c.accountNumber;
                      });
                      Navigator.of(ctx).pop();
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAndSend(AppStore store) async {
    if (_submitting) return;
    final cur = store.currencyObj;
    final amountCentimes = _amountCentimes;
    if (amountCentimes <= 0 || amountCentimes > store.currentBalanceCentimes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Insufficient balance for this transfer.')),
      );
      return;
    }

    final recipientName = _tab == 1
        ? '${Currency.byCode(_ownTargetCurrency).localizedName(context.isArabic)} Wallet'
        : _nameCtrl.text.trim();
    final recipientAcc =
        _tab == 1 ? _ownTargetCurrency : _accountCtrl.text.trim();

    // Step 1: Transaction confirmation sheet (Figma `151:6904`)
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('confirm_transfer'), style: AppText.title2),
              const SizedBox(height: 16),
              _ConfirmRow('From',
                  "${store.user?.fullName ?? 'John Doe'} (${cur.code})"),
              _ConfirmRow('To', recipientName),
              _ConfirmRow('Account', recipientAcc),
              _ConfirmRow('Amount', Money.format(amountCentimes, cur)),
              _ConfirmRow('Fee', context.tr('free_fee')),
              if (_noteCtrl.text.trim().isNotEmpty)
                _ConfirmRow('Note', _noteCtrl.text.trim()),
              const SizedBox(height: 20),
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

    // Step 2: 6-digit PIN (or biometrics) verification
    final ok = await showPasscodeVerificationSheet(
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
      title: context.tr('confirm_transfer'),
    );
    if (!ok || !mounted) return;

    setState(() => _submitting = true);
    final res = _tab == 1
        ? await store.exchangeCurrency(
            fromCode: store.selectedCurrency,
            toCode: _ownTargetCurrency,
            fromAmountCentimes: amountCentimes,
            idempotencyKey: _idempotencyKey,
          )
        : await store.sendTransfer(
            recipientName: recipientName,
            recipientAccount: recipientAcc,
            amountCentimes: amountCentimes,
            currency: store.selectedCurrency,
            note: _noteCtrl.text.trim(),
            idempotencyKey: _idempotencyKey,
          );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (res.success) _idempotencyKey = _uuid.v4();
    });
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transfer could not be completed.')),
      );
      return;
    }

    // Step 3: Successful transaction modal (Figma `151:7266`)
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
              child: const Icon(Icons.check_rounded,
                  color: AppColors.primary, size: 36),
            ),
            const SizedBox(height: 16),
            Text(context.tr('tx_success'), style: AppText.title2),
            const SizedBox(height: 6),
            Text(
              '${Money.format(amountCentimes, cur)} → $recipientName',
              style: AppText.footnote,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: context.tr('done'),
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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cur = store.currencyObj;
    final otherCurrencies =
        Currency.all.where((c) => c.code != cur.code).toList();
    if (_ownTargetCurrency == cur.code) {
      _ownTargetCurrency = otherCurrencies.first.code;
    }

    final balanceFormatted =
        Money.formatPlain(store.currentBalanceCentimes, compactWhole: true);
    final amountCentimes = _amountCentimes;
    final canContinue = !_submitting &&
        amountCentimes > 0 &&
        amountCentimes <= store.currentBalanceCentimes &&
        (_tab == 1 ||
            (_nameCtrl.text.trim().isNotEmpty &&
                _accountCtrl.text.trim().length >= 6));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(title: context.tr('transfer')),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FinEaseSegmentedPicker(
                      options: [
                        context.tr('standard_transfer'),
                        context.tr('own_transfer'),
                      ],
                      selectedIndex: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 16),

                    // Source account card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${store.user?.fullName ?? 'John Doe'} (${cur.symbol}$balanceFormatted)",
                            style: AppText.heading,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            store.user?.accountNumber ?? '167894264852',
                            style: AppText.footnote,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    if (_tab == 0) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: FinEaseInput(
                              label: context.tr('recipient_name'),
                              hint: 'Kristin Watson',
                              controller: _nameCtrl,
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () => _pickContact(store),
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                color: AppColors.white,
                                size: 24,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FinEaseInput(
                        label: context.tr('recipient_account'),
                        hint: '851593578426',
                        controller: _accountCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('to'),
                              style: AppText.caption1
                                  .copyWith(color: AppColors.primary),
                            ),
                            DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _ownTargetCurrency,
                                isExpanded: true,
                                items: otherCurrencies.map((c) {
                                  return DropdownMenuItem(
                                    value: c.code,
                                    child: Row(
                                      children: [
                                        CurrencyFlag(currency: c),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${c.localizedName(context.isArabic)} (${c.code})',
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _ownTargetCurrency = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // Amount box
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: amountCentimes > store.currentBalanceCentimes
                              ? AppColors.error
                              : AppColors.stroke,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: AppText.display,
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              prefixText: '${cur.symbol} ',
                              prefixStyle: AppText.display,
                              hintText: '0.00',
                              hintStyle:
                                  AppText.display.copyWith(color: AppColors.muted),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(context.tr('amount'), style: AppText.footnote),
                              const SizedBox(width: 8),
                              Flexible(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _amountCtrl.text = Money.formatEditable(
                                      store.currentBalanceCentimes,
                                    );
                                  }),
                                  child: Text(
                                    '${context.tr('current_balance')}: $balanceFormatted ${cur.code}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.end,
                                    style: AppText.footnoteMedium.copyWith(
                                      color: amountCentimes >
                                              store.currentBalanceCentimes
                                          ? AppColors.error
                                          : AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    FinEaseInput(
                      label: context.tr('note_optional'),
                      hint: 'e.g. Rent split',
                      controller: _noteCtrl,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: context.tr('continue'),
                loading: _submitting,
                onPressed: canContinue ? () => _confirmAndSend(store) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  final String label;
  final String value;
  const _ConfirmRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.footnote),
          Flexible(
            child: Text(
              value,
              style: AppText.footnoteSemibold,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
