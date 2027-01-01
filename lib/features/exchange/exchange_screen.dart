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

/// Multi-currency exchange screen matching Figma (`159:9864`, `159:10402`, `159:10772`).
class ExchangeScreen extends StatefulWidget {
  final String? initialFrom;
  final String? initialTo;
  final int? initialAmountCentimes;

  const ExchangeScreen({
    super.key,
    this.initialFrom,
    this.initialTo,
    this.initialAmountCentimes,
  });

  @override
  State<ExchangeScreen> createState() => _ExchangeScreenState();
}

class _ExchangeScreenState extends State<ExchangeScreen> {
  static const _uuid = Uuid();

  late String _fromCode;
  late String _toCode;
  late final TextEditingController _amountCtrl;
  String _idempotencyKey = _uuid.v4();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _fromCode = widget.initialFrom ?? 'USD';
    _toCode = widget.initialTo ?? (_fromCode == 'EUR' ? 'USD' : 'EUR');
    _amountCtrl = TextEditingController(
      text: widget.initialAmountCentimes != null
          ? Money.formatEditable(
              widget.initialAmountCentimes!,
              trimZeroCents: true,
            )
          : '100',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _fromCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  double get _displayRate => Currency.displayRate(_fromCode, _toCode);

  int get _toCentimes => Money.convertCentimes(
        amountCentimes: _fromCentimes,
        fromCode: _fromCode,
        toCode: _toCode,
      );

  void _swap() {
    setState(() {
      final tmp = _fromCode;
      _fromCode = _toCode;
      _toCode = tmp;
    });
  }

  Future<void> _executeExchange(AppStore store) async {
    if (_submitting) return;
    final fromCentimes = _fromCentimes;
    final toCentimes = _toCentimes;
    final fromCur = Currency.byCode(_fromCode);
    final toCur = Currency.byCode(_toCode);

    setState(() => _submitting = true);
    final res = await store.exchangeCurrency(
      fromCode: _fromCode,
      toCode: _toCode,
      fromAmountCentimes: fromCentimes,
      idempotencyKey: _idempotencyKey,
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (res.success) _idempotencyKey = _uuid.v4();
    });
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Insufficient balance in source wallet.')),
      );
      return;
    }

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
              child: const Icon(Icons.currency_exchange_rounded,
                  color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 16),
            Text(context.tr('exchange_complete'), style: AppText.title2),
            const SizedBox(height: 6),
            Text(
              '${Money.format(fromCentimes, fromCur)} → ${Money.format(toCentimes, toCur)}',
              style: AppText.heading.copyWith(color: AppColors.primary),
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
    final fromCur = Currency.byCode(_fromCode);
    final toCur = Currency.byCode(_toCode);
    final availableCentimes = store.balancesCentimes[_fromCode] ?? 0;
    final fromCentimes = _fromCentimes;
    final canExchange =
        !_submitting && fromCentimes > 0 && fromCentimes <= availableCentimes;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(title: context.tr('exchange_currency')),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${context.tr('exchange')} $_fromCode',
                        style: AppText.largeTitle),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.trending_up_rounded,
                              size: 16, color: AppColors.primary),
                          const SizedBox(width: 6),
                          Text(
                            '1 $_fromCode = ${_displayRate.toStringAsFixed(4)} $_toCode',
                            style: AppText.footnoteSemibold.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Convert (source) box
                    _CurrencyBox(
                      label: context.tr('convert'),
                      currency: fromCur,
                      controller: _amountCtrl,
                      helperText:
                          '${context.tr('balance')}: ${Money.format(availableCentimes, fromCur)}',
                      isError: fromCentimes > availableCentimes,
                      onMax: () => setState(
                        () => _amountCtrl.text =
                            Money.formatEditable(availableCentimes),
                      ),
                      onPickCurrency: (code) {
                        if (code == _toCode) _toCode = _fromCode;
                        setState(() => _fromCode = code);
                      },
                      onChanged: (_) => setState(() {}),
                    ),

                    // Swap button
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: GestureDetector(
                          onTap: _swap,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppColors.primary.withValues(alpha: 0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.swap_vert_rounded,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // To (destination) box
                    _CurrencyBox(
                      label: context.tr('to'),
                      currency: toCur,
                      readOnlyValue: Money.formatPlain(_toCentimes),
                      helperText:
                          '${context.tr('balance')}: ${Money.format(store.balancesCentimes[_toCode] ?? 0, toCur)}',
                      onPickCurrency: (code) {
                        if (code == _fromCode) _fromCode = _toCode;
                        setState(() => _toCode = code);
                      },
                    ),

                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(context.tr('finease_fee'),
                                  style: AppText.footnote),
                              Text(context.tr('free_fee'),
                                  style: AppText.footnoteSemibold),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(context.tr('delivery'),
                                  style: AppText.footnote),
                              Text(context.tr('instant'),
                                  style: AppText.footnoteSemibold),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: '${context.tr('convert')} $_fromCode → $_toCode',
                loading: _submitting,
                onPressed: canExchange ? () => _executeExchange(store) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrencyBox extends StatelessWidget {
  final String label;
  final Currency currency;
  final TextEditingController? controller;
  final String? readOnlyValue;
  final String helperText;
  final bool isError;
  final VoidCallback? onMax;
  final ValueChanged<String> onPickCurrency;
  final ValueChanged<String>? onChanged;

  const _CurrencyBox({
    required this.label,
    required this.currency,
    this.controller,
    this.readOnlyValue,
    required this.helperText,
    this.isError = false,
    this.onMax,
    required this.onPickCurrency,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError ? AppColors.error : AppColors.stroke,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: AppText.caption1.copyWith(color: AppColors.primary)),
              if (onMax != null)
                GestureDetector(
                  onTap: onMax,
                  child: Text(
                    context.tr('use_max'),
                    style: AppText.caption1.copyWith(color: AppColors.primary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: currency.code,
                  items: Currency.all.map((c) {
                    return DropdownMenuItem(
                      value: c.code,
                      child: Row(
                        children: [
                          CurrencyFlag(currency: c),
                          const SizedBox(width: 8),
                          Text(c.code, style: AppText.heading),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (v) {
                    if (v != null) onPickCurrency(v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: controller != null
                    ? TextField(
                        controller: controller,
                        textAlign: TextAlign.end,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: AppText.display.copyWith(fontSize: 28),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: '0',
                        ),
                        onChanged: onChanged,
                      )
                    : Text(
                        readOnlyValue ?? '0.00',
                        textAlign: TextAlign.end,
                        style: AppText.display.copyWith(
                          fontSize: 28,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            helperText,
            style: AppText.caption1.copyWith(
              color: isError ? AppColors.error : AppColors.body,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
