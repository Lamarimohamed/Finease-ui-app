import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../home/home_screen.dart';
import 'transaction_receipt_sheet.dart';

/// Filterable wallet transaction history screen reusing FinEase theme and tiles.
class TransactionHistoryScreen extends StatefulWidget {
  final String? initialCurrency;

  const TransactionHistoryScreen({super.key, this.initialCurrency});

  @override
  State<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  final _searchCtrl = TextEditingController();
  late TransactionFilter _filter = TransactionFilter(
    currency: widget.initialCurrency,
  );

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() => _filter = const TransactionFilter());
  }

  void _showCategoryPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.tr('filter_category'), style: AppText.title2),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(ctx.tr('filter_all')),
                    selected: _filter.category == null,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) {
                      setState(() => _filter = _filter.copyWith(clearCategory: true));
                      Navigator.of(ctx).pop();
                    },
                  ),
                  ...TxCategory.values.map((cat) {
                    return ChoiceChip(
                      label: Text(ctx.tr('cat_${cat.name}')),
                      selected: _filter.category == cat,
                      selectedColor: AppColors.primaryLight,
                      onSelected: (_) {
                        setState(() => _filter = _filter.copyWith(category: cat));
                        Navigator.of(ctx).pop();
                      },
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStatusPicker(BuildContext context) {
    const statuses = ['completed', 'pending', 'refunded', 'failed'];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.tr('filter_status'), style: AppText.title2),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(ctx.tr('filter_all')),
                    selected: _filter.status == null,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) {
                      setState(() => _filter = _filter.copyWith(clearStatus: true));
                      Navigator.of(ctx).pop();
                    },
                  ),
                  ...statuses.map((st) {
                    return ChoiceChip(
                      label: Text(ctx.tr('status_$st')),
                      selected: _filter.status == st,
                      selectedColor: AppColors.primaryLight,
                      onSelected: (_) {
                        setState(() => _filter = _filter.copyWith(status: st));
                        Navigator.of(ctx).pop();
                      },
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCurrencyPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.tr('filter_currency'), style: AppText.title2),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(ctx.tr('filter_all')),
                    selected: _filter.currency == null,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) {
                      setState(() => _filter = _filter.copyWith(clearCurrency: true));
                      Navigator.of(ctx).pop();
                    },
                  ),
                  ...Currency.all.map((cur) {
                    return ChoiceChip(
                      label: Text('${cur.code} (${cur.symbol.trim()})'),
                      selected: _filter.currency == cur.code,
                      selectedColor: AppColors.primaryLight,
                      onSelected: (_) {
                        setState(
                          () => _filter = _filter.copyWith(currency: cur.code),
                        );
                        Navigator.of(ctx).pop();
                      },
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final items = store.filterTransactions(_filter);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('tx_history'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: FinEaseInput(
                label: context.tr('search_transactions'),
                hint: context.tr('search_tx_hint'),
                controller: _searchCtrl,
                prefix: const Icon(
                  Icons.search_rounded,
                  color: AppColors.body,
                  size: 20,
                ),
                onChanged: (q) =>
                    setState(() => _filter = _filter.copyWith(query: q)),
              ),
            ),

            // Direction & date range chips
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _FilterChipItem(
                    label: context.tr('filter_all'),
                    selected: _filter.direction == TxDirectionFilter.all,
                    onTap: () => setState(
                      () => _filter = _filter.copyWith(
                        direction: TxDirectionFilter.all,
                      ),
                    ),
                  ),
                  _FilterChipItem(
                    label: context.tr('filter_incoming'),
                    selected: _filter.direction == TxDirectionFilter.incoming,
                    onTap: () => setState(
                      () => _filter = _filter.copyWith(
                        direction: TxDirectionFilter.incoming,
                      ),
                    ),
                  ),
                  _FilterChipItem(
                    label: context.tr('filter_outgoing'),
                    selected: _filter.direction == TxDirectionFilter.outgoing,
                    onTap: () => setState(
                      () => _filter = _filter.copyWith(
                        direction: TxDirectionFilter.outgoing,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _FilterChipItem(
                    label: _filter.category == null
                        ? context.tr('filter_category')
                        : context.tr('cat_${_filter.category!.name}'),
                    selected: _filter.category != null,
                    onTap: () => _showCategoryPicker(context),
                  ),
                  _FilterChipItem(
                    label: _filter.status == null
                        ? context.tr('filter_status')
                        : context.tr('status_${_filter.status!}'),
                    selected: _filter.status != null,
                    onTap: () => _showStatusPicker(context),
                  ),
                  _FilterChipItem(
                    label: _filter.currency ?? context.tr('filter_currency'),
                    selected: _filter.currency != null,
                    onTap: () => _showCurrencyPicker(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),
            // Date range row + clear button
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _DateChip(
                    label: context.tr('filter_all_dates'),
                    selected: _filter.dateRange == TxDateRangeFilter.all,
                    onTap: () => setState(
                      () => _filter =
                          _filter.copyWith(dateRange: TxDateRangeFilter.all),
                    ),
                  ),
                  _DateChip(
                    label: context.tr('filter_today'),
                    selected: _filter.dateRange == TxDateRangeFilter.today,
                    onTap: () => setState(
                      () => _filter =
                          _filter.copyWith(dateRange: TxDateRangeFilter.today),
                    ),
                  ),
                  _DateChip(
                    label: context.tr('filter_7d'),
                    selected: _filter.dateRange == TxDateRangeFilter.last7Days,
                    onTap: () => setState(
                      () => _filter = _filter.copyWith(
                        dateRange: TxDateRangeFilter.last7Days,
                      ),
                    ),
                  ),
                  _DateChip(
                    label: context.tr('filter_30d'),
                    selected: _filter.dateRange == TxDateRangeFilter.last30Days,
                    onTap: () => setState(
                      () => _filter = _filter.copyWith(
                        dateRange: TxDateRangeFilter.last30Days,
                      ),
                    ),
                  ),
                  if (!_filter.isDefault)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4),
                      child: ActionChip(
                        label: Text(
                          context.tr('filter_clear'),
                          style: AppText.caption1.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        onPressed: _clearFilters,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 10),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          context.tr('no_matching_transactions'),
                          style: AppText.footnote,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.stroke),
                          ),
                          child: Column(
                            children: items.asMap().entries.map((e) {
                              final isLast = e.key == items.length - 1;
                              return Column(
                                children: [
                                  TransactionTile(
                                    tx: e.value,
                                    onTap: () => showTransactionReceiptSheet(
                                      context,
                                      e.value,
                                      isDemoLedger: store.isDemoLedger,
                                    ),
                                  ),
                                  if (!isLast)
                                    const Divider(indent: 58, endIndent: 12),
                                ],
                              );
                            }).toList(),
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

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppColors.primaryLight,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DateChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label, style: AppText.caption1),
        selected: selected,
        selectedColor: AppColors.primaryLight,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
