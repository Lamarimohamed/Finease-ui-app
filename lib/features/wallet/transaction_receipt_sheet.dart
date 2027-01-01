import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Pure-Dart formatter producing clean, shareable/copyable text receipts.
class TransactionReceiptFormatter {
  TransactionReceiptFormatter._();

  static String formatPlainText(
    AppTransaction tx, {
    bool isDemoLedger = true,
  }) {
    final cur = Currency.byCode(tx.currency);
    final amount = Money.format(tx.amountCentimes, cur, signed: true);
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(tx.date);
    final lines = <String>[
      'FinEase Receipt${isDemoLedger ? ' (Demo)' : ''}',
      '------------------------',
      'Title: ${tx.title}',
      'Details: ${tx.subtitle}',
      'Amount: $amount (${tx.currency})',
      'Status: ${tx.status.toUpperCase()}',
      'Category: ${tx.category.name}',
      'Date: $dateStr',
      if (tx.note != null && tx.note!.trim().isNotEmpty) 'Note: ${tx.note!.trim()}',
      'Reference: ${tx.id}',
    ];
    return lines.join('\n');
  }
}

/// Shows a formatted, copyable FinEase transaction receipt bottom sheet.
void showTransactionReceiptSheet(
  BuildContext context,
  AppTransaction tx, {
  bool isDemoLedger = true,
}) {
  final cur = Currency.byCode(tx.currency);
  final formatted = Money.format(tx.amountCentimes, cur, signed: true);
  final statusLower = tx.status.toLowerCase();

  Color statusColor;
  String statusKey;
  switch (statusLower) {
    case 'pending':
      statusColor = AppColors.primary;
      statusKey = 'status_pending';
      break;
    case 'refunded':
      statusColor = AppColors.primary;
      statusKey = 'status_refunded';
      break;
    case 'failed':
      statusColor = AppColors.error;
      statusKey = 'status_failed';
      break;
    default:
      statusColor = AppColors.success;
      statusKey = 'status_completed';
  }

  final refShort =
      tx.id.length > 16 ? tx.id.substring(0, 16) : tx.id;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.stroke,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                ctx.tr('receipt_title'),
                style: AppText.footnoteSemibold,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                formatted,
                style: AppText.display.copyWith(
                  color: tx.isIncome ? AppColors.primary : AppColors.heading,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                tx.title,
                style: AppText.heading,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  ctx.tr(statusKey),
                  style: AppText.caption1.copyWith(color: statusColor),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.stroke),
              ),
              child: Column(
                children: [
                  _ReceiptRow(ctx.tr('receipt_method'), tx.subtitle),
                  _ReceiptRow(
                    ctx.tr('receipt_category'),
                    ctx.tr('cat_${tx.category.name}'),
                  ),
                  _ReceiptRow(ctx.tr('receipt_currency'), tx.currency),
                  _ReceiptRow(
                    ctx.tr('receipt_date'),
                    DateFormat('MMM d, yyyy • HH:mm').format(tx.date),
                  ),
                  if (tx.note != null && tx.note!.trim().isNotEmpty)
                    _ReceiptRow(ctx.tr('receipt_note'), tx.note!.trim()),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Text(
                          ctx.tr('receipt_reference'),
                          style: AppText.footnote,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            refShort,
                            style: AppText.footnoteSemibold,
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: tx.id));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(ctx.tr('reference_copied')),
                              ),
                            );
                          },
                          child: const Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (isDemoLedger) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  ctx.tr('demo_ledger_note'),
                  style: AppText.caption1.copyWith(fontWeight: FontWeight.w400),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            const SizedBox(height: 16),
            SecondaryButton(
              label: ctx.tr('receipt_copy'),
              onPressed: () {
                final text = TransactionReceiptFormatter.formatPlainText(
                  tx,
                  isDemoLedger: isDemoLedger,
                );
                Clipboard.setData(ClipboardData(text: text));
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.tr('receipt_copied'))),
                );
              },
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: ctx.tr('done'),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReceiptRow(this.label, this.value);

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
