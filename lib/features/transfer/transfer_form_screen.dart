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
import '../qr/qr_scanner_screen.dart';
import '../wallet/transaction_receipt_sheet.dart';

/// Transfer Form screen faithfully matching Figma `Transfer screen 1` (`149:5681`).
///
/// Enforces pre-confirmation recipient verification (by phone, account number,
/// saved contact, or scanned QR) so the verified full name is shown BEFORE
/// confirming, followed by review sheet, 6-digit PIN, and receipt.
class TransferFormScreen extends StatefulWidget {
  final Contact? initialContact;
  final bool initialOwnTransfer;
  final RecipientLookupResult? initialVerifiedRecipient;
  final int? initialAmountCentimes;

  const TransferFormScreen({
    super.key,
    this.initialContact,
    this.initialOwnTransfer = false,
    this.initialVerifiedRecipient,
    this.initialAmountCentimes,
  });

  @override
  State<TransferFormScreen> createState() => _TransferFormScreenState();
}

class _TransferFormScreenState extends State<TransferFormScreen> {
  static const _uuid = Uuid();

  late int _tab; // 0: Standard transfer, 1: Own transfer
  late final TextEditingController _identifierCtrl;
  late final TextEditingController _amountCtrl;
  final _noteCtrl = TextEditingController();
  String _ownTargetCurrency = 'EUR';
  String _idempotencyKey = _uuid.v4();
  bool _submitting = false;
  bool _lookingUp = false;
  String? _lookupError;
  RecipientLookupResult? _verifiedRecipient;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialOwnTransfer ? 1 : 0;
    if (widget.initialVerifiedRecipient != null) {
      _verifiedRecipient = widget.initialVerifiedRecipient;
      _identifierCtrl = TextEditingController(
        text: widget.initialVerifiedRecipient!.accountNumber,
      );
    } else if (widget.initialContact != null) {
      final c = widget.initialContact!;
      _verifiedRecipient = RecipientLookupResult(
        fullName: c.name,
        accountNumber: c.accountNumber,
        bank: c.bank ?? 'Finease Demo',
      );
      _identifierCtrl = TextEditingController(text: c.accountNumber);
    } else {
      _identifierCtrl = TextEditingController();
    }
    final initAmt = widget.initialAmountCentimes ??
        widget.initialVerifiedRecipient?.requestedAmountCentimes;
    _amountCtrl = TextEditingController(
      text: initAmt != null && initAmt > 0
          ? Money.formatEditable(initAmt, trimZeroCents: true)
          : '',
    );
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int get _amountCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  Future<void> _verifyRecipient(AppStore store, {String? overrideQuery}) async {
    final query = (overrideQuery ?? _identifierCtrl.text).trim();
    if (query.isEmpty) return;
    setState(() {
      _lookingUp = true;
      _lookupError = null;
    });
    final found = await store.lookupRecipient(query);
    if (!mounted) return;
    if (found == null) {
      setState(() {
        _lookingUp = false;
        _verifiedRecipient = null;
        _lookupError = context.tr('recipient_not_found');
      });
      return;
    }
    setState(() {
      _lookingUp = false;
      _verifiedRecipient = found;
      _lookupError = null;
      _identifierCtrl.text = found.accountNumber;
      if (found.requestedAmountCentimes != null &&
          found.requestedAmountCentimes! > 0) {
        _amountCtrl.text = Money.formatEditable(
          found.requestedAmountCentimes!,
          trimZeroCents: true,
        );
      }
    });
  }

  Future<void> _scanQr(AppStore store) async {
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
          demoSampleLabel: '${context.tr('qr_use_demo_scan')} (Yasmine Mansouri)',
        ),
      ),
    );
    if (!mounted || raw == null || raw.isEmpty) return;
    await _verifyRecipient(store, overrideQuery: raw);
  }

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
                        _verifiedRecipient = RecipientLookupResult(
                          fullName: c.name,
                          accountNumber: c.accountNumber,
                          bank: c.bank ?? 'Finease Demo',
                        );
                        _identifierCtrl.text = c.accountNumber;
                        _lookupError = null;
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

    if (_tab == 0 && _verifiedRecipient == null) {
      setState(() => _lookupError = context.tr('verify_before_send'));
      return;
    }

    final recipientName = _tab == 1
        ? '${Currency.byCode(_ownTargetCurrency).localizedName(context.isArabic)} Wallet'
        : _verifiedRecipient!.fullName;
    final recipientAcc =
        _tab == 1 ? _ownTargetCurrency : _verifiedRecipient!.accountNumber;

    // Step 1: Transaction review sheet (verified recipient full name shown before confirming)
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

    // Step 3: Successful transaction modal with direct receipt action
    final createdTx = res.transaction;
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
            if (createdTx != null) ...[
              SecondaryButton(
                label: context.tr('view_receipt'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  showTransactionReceiptSheet(
                    context,
                    createdTx,
                    isDemoLedger: store.isDemoLedger,
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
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
        (_tab == 1 || _verifiedRecipient != null);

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
                              label: context.tr('recipient_lookup_label'),
                              hint: context.tr('recipient_lookup_hint'),
                              controller: _identifierCtrl,
                              errorText: _lookupError,
                              onChanged: (_) => setState(() {
                                _verifiedRecipient = null;
                                _lookupError = null;
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => _scanQr(store),
                            child: Container(
                              width: 48,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.stroke),
                              ),
                              child: const Icon(
                                Icons.qr_code_scanner_rounded,
                                color: AppColors.primary,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => _pickContact(store),
                            child: Container(
                              width: 48,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                color: AppColors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_verifiedRecipient == null)
                        SecondaryButton(
                          height: 42,
                          label: context.tr('verify_recipient'),
                          onPressed: (_lookingUp ||
                                  _identifierCtrl.text.trim().length < 6)
                              ? null
                              : () => _verifyRecipient(store),
                        )
                      else
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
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
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr('verified_recipient_label'),
                                      style: AppText.caption1.copyWith(
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    Text(
                                      _verifiedRecipient!.fullName,
                                      style: AppText.heading,
                                    ),
                                    Text(
                                      '${_verifiedRecipient!.bank} • ${_verifiedRecipient!.accountNumber}',
                                      style: AppText.caption1,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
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
