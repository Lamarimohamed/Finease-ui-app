import '../../data/models.dart';

/// Direction filter for wallet transaction history.
enum TxDirectionFilter { all, incoming, outgoing }

/// Date range presets for wallet transaction history.
enum TxDateRangeFilter { all, today, last7Days, last30Days }

/// Immutable filter specification for wallet transaction history.
class TransactionFilter {
  final String query;
  final TxDirectionFilter direction;
  final TxType? type;
  final TxCategory? category;
  final String? status; // 'completed' | 'pending' | 'refunded' | 'failed'
  final String? currency;
  final TxDateRangeFilter dateRange;

  const TransactionFilter({
    this.query = '',
    this.direction = TxDirectionFilter.all,
    this.type,
    this.category,
    this.status,
    this.currency,
    this.dateRange = TxDateRangeFilter.all,
  });

  bool get isDefault =>
      query.trim().isEmpty &&
      direction == TxDirectionFilter.all &&
      type == null &&
      category == null &&
      status == null &&
      currency == null &&
      dateRange == TxDateRangeFilter.all;

  TransactionFilter copyWith({
    String? query,
    TxDirectionFilter? direction,
    TxType? type,
    bool clearType = false,
    TxCategory? category,
    bool clearCategory = false,
    String? status,
    bool clearStatus = false,
    String? currency,
    bool clearCurrency = false,
    TxDateRangeFilter? dateRange,
  }) =>
      TransactionFilter(
        query: query ?? this.query,
        direction: direction ?? this.direction,
        type: clearType ? null : (type ?? this.type),
        category: clearCategory ? null : (category ?? this.category),
        status: clearStatus ? null : (status ?? this.status),
        currency: clearCurrency ? null : (currency ?? this.currency),
        dateRange: dateRange ?? this.dateRange,
      );

  /// Applies this filter to [transactions], returning matches sorted newest-first.
  List<AppTransaction> apply(
    List<AppTransaction> transactions, {
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final q = query.trim().toLowerCase();

    final matches = transactions.where((tx) {
      if (q.isNotEmpty) {
        final inTitle = tx.title.toLowerCase().contains(q);
        final inSub = tx.subtitle.toLowerCase().contains(q);
        final inNote = (tx.note ?? '').toLowerCase().contains(q);
        final inId = tx.id.toLowerCase().contains(q);
        if (!inTitle && !inSub && !inNote && !inId) return false;
      }

      if (direction == TxDirectionFilter.incoming && tx.amountCentimes <= 0) {
        return false;
      }
      if (direction == TxDirectionFilter.outgoing && tx.amountCentimes >= 0) {
        return false;
      }
      if (type != null && tx.type != type) return false;
      if (category != null && tx.category != category) return false;
      if (status != null && tx.status.toLowerCase() != status!.toLowerCase()) {
        return false;
      }
      if (currency != null && tx.currency != currency) return false;

      switch (dateRange) {
        case TxDateRangeFilter.all:
          break;
        case TxDateRangeFilter.today:
          final startOfDay = DateTime(refNow.year, refNow.month, refNow.day);
          if (tx.date.isBefore(startOfDay)) return false;
          break;
        case TxDateRangeFilter.last7Days:
          if (tx.date.isBefore(refNow.subtract(const Duration(days: 7)))) {
            return false;
          }
          break;
        case TxDateRangeFilter.last30Days:
          if (tx.date.isBefore(refNow.subtract(const Duration(days: 30)))) {
            return false;
          }
          break;
      }

      return true;
    }).toList();

    matches.sort((a, b) => b.date.compareTo(a.date));
    return matches;
  }
}
