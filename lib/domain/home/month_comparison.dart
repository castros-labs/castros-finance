import 'package:castros_contracts/castros_contracts.dart';

/// Figures of a month, or of its first days.
final class MonthFigures {
  const MonthFigures({required this.income, required this.expense, required this.activity});

  final Money income;
  final Money expense;

  /// Activities: in minus out.
  final Money activity;

  bool get hasActivity => !activity.isZero;

  /// `(income + activity − expense) / income`, whole percent; null without income.
  int? get savingsRatePct => income.isPositive ? (income + activity - expense).ratio(100, income.cents).cents : null;
}

/// "Este mês" of the home screen (docs/04-domain/net-worth-and-dashboards.md;
/// finance-month-comparison.json). It only reads the summaries of two months.
final class MonthComparison {
  const MonthComparison._(this.current, this.previous, this.previousDate);

  final MonthFigures current;

  /// The previous month up to [previousDate]; null when there is nothing fair to compare with.
  final MonthFigures? previous;

  /// Same day of the previous month, or its last one when all of it counts.
  final LisbonDate previousDate;

  bool get isWholeMonth => previousDate.day == previousDate.yearMonth.lengthInDays;

  factory MonthComparison.of(
    LisbonDate today, {
    required FinanceMonthSummary? current,
    required FinanceMonthSummary? previous,
  }) {
    final before = today.yearMonth.addMonths(-1);
    final isWhole = today.day >= before.lengthInDays || today.day == today.yearMonth.lengthInDays;
    return MonthComparison._(
      _total(current),
      previous == null
          ? null
          : isWhole
          ? _total(previous)
          : _upTo(today.day, previous),
      isWhole ? before.lastDay : LisbonDate(before.year, before.month, today.day),
    );
  }

  static MonthFigures _total(FinanceMonthSummary? summary) => MonthFigures(
    income: summary?.incomeCents ?? Money.zero,
    expense: summary?.expenseCents ?? Money.zero,
    activity: (summary?.activityInCents ?? Money.zero) - (summary?.activityOutCents ?? Money.zero),
  );

  /// Null when the days do not add up to the totals: the month was recorded before they existed.
  static MonthFigures? _upTo(int day, FinanceMonthSummary summary) {
    final total = _total(summary);
    Money? sum(Map<String, Money>? days, Money total) {
      final entries = (days ?? const <String, Money>{}).entries;
      if (Money.sum(entries.map((e) => e.value)) != total) return null;
      return Money.sum(entries.where((e) => int.parse(e.key) <= day).map((e) => e.value));
    }

    final income = sum(summary.incomeByDay, total.income);
    final expense = sum(summary.expenseByDay, total.expense);
    final activity = sum(summary.activityByDay, total.activity);
    if (income == null || expense == null || activity == null) return null;
    return MonthFigures(income: income, expense: expense, activity: activity);
  }
}

/// The [count] expense categories with the highest amounts. Without an id: "Por categorizar", what
/// the categories do not explain.
List<({String? categoryId, Money amount})> topCategories(
  FinanceMonthSummary? summary, {
  required bool Function(String categoryId) isExpense,
  int count = 3,
}) {
  if (summary == null) return const [];
  final amounts = <({String? categoryId, Money amount})>[
    for (final MapEntry(key: id, value: amount) in (summary.byCategory ?? const {}).entries)
      if (isExpense(id)) (categoryId: id, amount: amount),
  ];
  amounts.add((categoryId: null, amount: summary.expenseCents - Money.sum(amounts.map((e) => e.amount))));
  // Ties: by id, with "Por categorizar" at the end.
  amounts.sort((a, b) {
    final byAmount = b.amount.compareTo(a.amount);
    if (byAmount != 0) return byAmount;
    return switch ((a.categoryId, b.categoryId)) {
      (final a?, final b?) => a.compareTo(b),
      (null, _) => 1,
      _ => -1,
    };
  });
  return [...amounts.where((e) => e.amount.isPositive).take(count)];
}
