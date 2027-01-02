import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Insights screen faithfully matching Figma `Insights screen 1` (`178:11359`):
/// - Monthly bar chart (Jul - Dec)
/// - Average monthly spending & Spending this month KPIs
/// - Category breakdown with percentage of overall spending
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  int _mode = 0; // 0: Expenses, 1: Income
  int _selectedMonth = 5; // 0..5 (Jul..Dec)

  static const _months = ['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _monthsAr = [
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// Demo historical monthly totals stored in integer centimes.
  static const _baseMonthlyExpenseCentimes = [
    185000,
    260000,
    210000,
    285000,
    230000,
    0,
  ];
  static const _baseMonthlyIncomeCentimes = [
    320000,
    340000,
    290000,
    380000,
    350000,
    0,
  ];

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cur = store.currencyObj;
    final months = context.isArabic ? _monthsAr : _months;

    final liveExpenseCentimes = store.totalSpentCentimes(cur.code);
    final liveIncomeCentimes = store.totalIncomeCentimes(cur.code);

    final monthlyCentimes = List<int>.generate(6, (i) {
      if (i == 5) {
        return _mode == 0
            ? (liveExpenseCentimes > 0 ? liveExpenseCentimes : 52000)
            : (liveIncomeCentimes > 0 ? liveIncomeCentimes : 150000);
      }
      return _mode == 0
          ? _baseMonthlyExpenseCentimes[i]
          : _baseMonthlyIncomeCentimes[i];
    });

    final totalMonthly = monthlyCentimes.reduce((a, b) => a + b);
    final averageCentimes = totalMonthly ~/ monthlyCentimes.length;
    final selectedCentimes = monthlyCentimes[_selectedMonth];
    final maxCentimes = monthlyCentimes.reduce((a, b) => a > b ? a : b);
    final maxY =
        (Money.toDisplayDouble(maxCentimes) * 1.2).clamp(1000.0, 100000.0);

    // Live spending by category (integer centimes)
    final byCat = store.spendingByCategoryCentimes(cur.code);
    final totalCatCentimes = byCat.values.fold<int>(0, (a, b) => a + b);
    final sortedCats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(context.tr('insights'), style: AppText.largeTitle),
            const SizedBox(height: 12),

            FinEaseSegmentedPicker(
              options: [context.tr('expenses'), context.tr('income')],
              selectedIndex: _mode,
              onChanged: (i) => setState(() => _mode = i),
            ),

            const SizedBox(height: 16),

            // Monthly Bar Chart Card (matches Figma Jul..Dec chart)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.stroke),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Money.format(selectedCentimes, cur),
                              style:
                                  AppText.title2.copyWith(fontFamily: 'Satoshi'),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${_mode == 0 ? context.tr('expenses') : context.tr('income')} • ${months[_selectedMonth]}',
                              style: AppText.caption1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              Money.format(averageCentimes, cur),
                              style: AppText.subheadingSemibold.copyWith(
                                fontFamily: 'Satoshi',
                                color: AppColors.primary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              context.tr('monthly_avg'),
                              style: AppText.caption1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 190,
                    child: BarChart(
                      BarChartData(
                        maxY: maxY,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: maxY / 4,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: AppColors.stroke,
                            strokeWidth: 1,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchCallback: (event, response) {
                            if (event.isInterestedForInteractions &&
                                response?.spot != null) {
                              setState(
                                () => _selectedMonth =
                                    response!.spot!.touchedBarGroupIndex,
                              );
                            }
                          },
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 44,
                              getTitlesWidget: (v, _) {
                                if (v == 0) return const SizedBox.shrink();
                                return Text(
                                  '${cur.symbol}${(v / 1000).toStringAsFixed(1)}k',
                                  style: AppText.caption2
                                      .copyWith(color: AppColors.body),
                                );
                              },
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (v, _) {
                                final idx = v.toInt();
                                if (idx < 0 || idx >= months.length) {
                                  return const SizedBox.shrink();
                                }
                                final active = idx == _selectedMonth;
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    months[idx],
                                    style: AppText.caption2.copyWith(
                                      color: active
                                          ? AppColors.primary
                                          : AppColors.body,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(monthlyCentimes.length, (i) {
                          final active = i == _selectedMonth;
                          return BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: Money.toDisplayDouble(monthlyCentimes[i]),
                                width: 22,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                                color: active
                                    ? AppColors.primary
                                    : AppColors.primary.withValues(alpha: 0.25),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // KPI Summary Row
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    value: Money.format(averageCentimes, cur),
                    label: context.tr('avg_monthly_spending'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiCard(
                    value: Money.format(liveExpenseCentimes, cur),
                    label: context.tr('spending_this_month'),
                    highlight: true,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            Text(context.tr('expenses_by_cat'), style: AppText.footnoteSemibold),
            const SizedBox(height: 10),

            if (sortedCats.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: const Text(
                  'Make a transfer or card payment to see your category breakdown.',
                  style: AppText.footnote,
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Column(
                  children: sortedCats.asMap().entries.map((entry) {
                    final cat = entry.value.key;
                    final amtCentimes = entry.value.value;
                    final pct = totalCatCentimes > 0
                        ? (amtCentimes * 100 / totalCatCentimes)
                        : 0.0;
                    final isLast = entry.key == sortedCats.length - 1;
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _categoryIcon(cat),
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
                                      _categoryLabel(cat),
                                      style: AppText.subheadingSemibold,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${pct.toStringAsFixed(0)}% of overall spending',
                                      style: AppText.caption1,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                Money.format(amtCentimes, cur),
                                style: AppText.subheadingSemibold.copyWith(
                                  fontFamily: 'Satoshi',
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLast) const Divider(indent: 64, endIndent: 14),
                      ],
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _categoryLabel(TxCategory c) {
    switch (c) {
      case TxCategory.transfers:
        return 'Transfers';
      case TxCategory.topUps:
        return 'Top-ups';
      case TxCategory.exchange:
        return 'Currency Exchange';
      case TxCategory.shopping:
        return 'Shopping & Clothing';
      case TxCategory.food:
        return 'Food & Grocery';
      case TxCategory.transport:
        return 'Traveling & Transport';
      case TxCategory.bills:
        return 'Bills & Subscriptions';
      case TxCategory.other:
        return 'General';
    }
  }

  IconData _categoryIcon(TxCategory c) {
    switch (c) {
      case TxCategory.transfers:
        return Icons.swap_horiz_rounded;
      case TxCategory.topUps:
        return Icons.add_circle_outline_rounded;
      case TxCategory.exchange:
        return Icons.currency_exchange_rounded;
      case TxCategory.shopping:
        return Icons.shopping_bag_outlined;
      case TxCategory.food:
        return Icons.restaurant_outlined;
      case TxCategory.transport:
        return Icons.directions_car_outlined;
      case TxCategory.bills:
        return Icons.receipt_long_outlined;
      case TxCategory.other:
        return Icons.category_outlined;
    }
  }
}

class _KpiCard extends StatelessWidget {
  final String value;
  final String label;
  final bool highlight;

  const _KpiCard({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlight ? AppColors.primary : AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: highlight ? null : Border.all(color: AppColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppText.heading.copyWith(
              fontFamily: 'Satoshi',
              fontSize: 20,
              color: highlight ? AppColors.white : AppColors.heading,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppText.caption1.copyWith(
              color: highlight ? Colors.white70 : AppColors.body,
            ),
          ),
        ],
      ),
    );
  }
}
