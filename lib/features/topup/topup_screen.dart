import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Top-Up Account flow matching Figma (`83:3808`, `84:3911`, `84:4026`, `85:5438`).
class TopUpScreen extends StatefulWidget {
  const TopUpScreen({super.key});

  @override
  State<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends State<TopUpScreen> {
  static const _uuid = Uuid();

  final _amountCtrl = TextEditingController(text: '250');
  final _cardNumCtrl = TextEditingController(text: '4242 4242 4242 4242');
  final _expiryCtrl = TextEditingController(text: '09/28');
  final _cvvCtrl = TextEditingController(text: '321');
  int _methodIndex = 0; // 0: card, 1: open banking, 2: manual transfer
  String _selectedBank = 'Chase Bank';
  bool _processing = false;
  String _idempotencyKey = _uuid.v4();

  static const _quickAmounts = [50, 100, 250, 500];
  static const _banks = [
    'Chase Bank',
    'Bank of America',
    'Wells Fargo',
    'Citibank',
    'HSBC',
  ];

  @override
  void dispose() {
    _amountCtrl.dispose();
    _cardNumCtrl.dispose();
    _expiryCtrl.dispose();
    _cvvCtrl.dispose();
    super.dispose();
  }

  int get _amountCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  Future<void> _submit() async {
    final amountCentimes = _amountCentimes;
    if (_processing || amountCentimes <= 0) return;
    setState(() => _processing = true);
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;

    final store = context.read<AppStore>();
    final digitsOnly = _cardNumCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final safeLast4 = digitsOnly.length >= 4
        ? digitsOnly.substring(digitsOnly.length - 4)
        : digitsOnly.padLeft(4, '0');
    final methodLabel = _methodIndex == 0
        ? 'Demo Card •••• $safeLast4'
        : _methodIndex == 1
            ? 'Open banking • $_selectedBank'
            : 'Manual bank transfer';

    final res = await store.topUp(
      amountCentimes: amountCentimes,
      currency: store.selectedCurrency,
      methodLabel: methodLabel,
      idempotencyKey: _idempotencyKey,
    );
    if (!mounted) return;
    setState(() {
      _processing = false;
      if (res.success) _idempotencyKey = _uuid.v4();
    });
    if (!res.success) return;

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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cur = store.currencyObj;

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
                    // Amount box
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
                      title: context.tr('debit_credit_card'),
                      subtitle: 'Visa / Mastercard',
                      selected: _methodIndex == 0,
                      onTap: () => setState(() => _methodIndex = 0),
                    ),
                    const SizedBox(height: 8),
                    _MethodTile(
                      icon: Icons.account_balance_rounded,
                      title: context.tr('open_banking'),
                      subtitle: _selectedBank,
                      selected: _methodIndex == 1,
                      onTap: () => setState(() => _methodIndex = 1),
                    ),
                    const SizedBox(height: 8),
                    _MethodTile(
                      icon: Icons.receipt_long_rounded,
                      title: context.tr('transfer_manually'),
                      subtitle: 'IBAN / SWIFT',
                      selected: _methodIndex == 2,
                      onTap: () => setState(() => _methodIndex = 2),
                    ),

                    const SizedBox(height: 18),

                    if (_methodIndex == 0) ...[
                      FinEaseInput(
                        label: 'Card number',
                        controller: _cardNumCtrl,
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FinEaseInput(
                              label: 'Expiry (MM/YY)',
                              controller: _expiryCtrl,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FinEaseInput(
                              label: 'Security code',
                              controller: _cvvCtrl,
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                    ] else if (_methodIndex == 1) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedBank,
                            isExpanded: true,
                            items: _banks
                                .map((b) =>
                                    DropdownMenuItem(value: b, child: Text(b)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedBank = v);
                            },
                          ),
                        ),
                      ),
                    ] else ...[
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
                            const Text('Your FinEase Account Details',
                                style: AppText.subheadingSemibold),
                            const SizedBox(height: 10),
                            _CopyRow(
                              label: 'Account holder',
                              value: store.user?.fullName ?? 'John Doe',
                            ),
                            _CopyRow(
                              label: 'Account number',
                              value: store.user?.accountNumber ?? '167894264852',
                            ),
                            const _CopyRow(
                              label: 'Routing / SWIFT',
                              value: 'FINEUS33XXX',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: _methodIndex == 2
                    ? 'Simulate incoming deposit'
                    : '${context.tr('add')} ${Money.format(_amountCentimes, cur)}',
                loading: _processing,
                onPressed: _amountCentimes > 0 ? _submit : null,
              ),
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
                  Text(subtitle, style: AppText.caption1),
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.footnote),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$label copied')),
              );
            },
            child: Row(
              children: [
                Text(value, style: AppText.footnoteSemibold),
                const SizedBox(width: 6),
                const Icon(Icons.copy, size: 14, color: AppColors.primary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
