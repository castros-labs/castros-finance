import 'package:castros_contracts/castros_contracts.dart';

/// Months of a recurring transaction (RF-FIN-18; finance-recurring.json).
abstract final class RecurringRules {
  /// Every month has them, so a date never has to move.
  static const lastDay = 28;

  static LisbonDate dateIn(YearMonth month, int day) => LisbonDate(month.year, month.month, day);

  /// First date on [day] that is not before [from] and whose month is after [after], the last one
  /// that already has a transaction.
  static LisbonDate firstDue(int day, {required LisbonDate from, YearMonth? after}) {
    var month = from.day > day ? from.yearMonth.addMonths(1) : from.yearMonth;
    if (after != null && !month.isAfter(after)) month = after.addMonths(1);
    return dateIn(month, day);
  }

  /// First date that can be chosen when the owner creates or changes one. Months that are late (a
  /// deleted account kept them from being created) stay while the day is the same.
  static LisbonDate earliest(int day, {required LisbonDate today, FinanceRecurring? before, YearMonth? after}) {
    final first = firstDue(day, from: today, after: before?.lastGeneratedMonth ?? after);
    final isKept = before != null && before.active && before.dayOfMonth == day && before.nextDueDate.isBefore(first);
    return isKept ? before.nextDueDate : first;
  }

  /// Dates that need a transaction, up to [until].
  static List<LisbonDate> datesUntil(FinanceRecurring recurring, LisbonDate until) {
    if (!recurring.active) return const [];
    return [
      for (
        var month = recurring.nextDueDate.yearMonth;
        !_isOver(month, recurring.endMonth) && !dateIn(month, recurring.dayOfMonth).isAfter(until);
        month = month.addMonths(1)
      )
        dateIn(month, recurring.dayOfMonth),
    ];
  }

  /// The document after the transaction of [month] is created. It stops by itself after the last one.
  static FinanceRecurring advance(FinanceRecurring recurring, YearMonth month) {
    final next = month.addMonths(1);
    return recurring.copyWith(
      lastGeneratedMonth: month,
      nextDueDate: dateIn(next, recurring.dayOfMonth),
      active: recurring.active && !_isOver(next, recurring.endMonth),
    );
  }

  /// How many are left, or null when there is no end.
  static int? remaining(LisbonDate nextDueDate, YearMonth? endMonth) {
    if (endMonth == null) return null;
    final next = nextDueDate.yearMonth;
    final left = (endMonth.year - next.year) * 12 + endMonth.month - next.month + 1;
    return left < 0 ? 0 : left;
  }

  /// The last month went by, as opposed to stopped by the owner.
  static bool hasEnded(FinanceRecurring recurring) =>
      !recurring.active && _isOver(recurring.nextDueDate.yearMonth, recurring.endMonth);

  static bool _isOver(YearMonth month, YearMonth? endMonth) => endMonth != null && month.isAfter(endMonth);
}
