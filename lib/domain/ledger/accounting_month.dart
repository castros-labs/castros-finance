import 'package:castros_contracts/castros_contracts.dart';

/// A statement to create together with what goes into it.
typedef NewStatement = ({String accountId, CardStatement period});

/// Where a credit card transaction belongs (RF-FIN-28, 29).
final class CardStatement {
  const CardStatement({
    required this.closingMonth,
    required this.accountingMonth,
    required this.start,
    required this.end,
  });

  /// Statement that holds a purchase of [date].
  factory CardStatement.of(LisbonDate date, FinanceCreditCard card) {
    final closingMonth = date.day <= card.closingDay ? date.yearMonth : date.yearMonth.addMonths(1);
    return CardStatement(
      closingMonth: closingMonth,
      // Paid after the closing day of the same month, or in the month after.
      accountingMonth: card.paymentDay > card.closingDay ? closingMonth : closingMonth.addMonths(1),
      start: _closingDate(closingMonth.addMonths(-1), card.closingDay).addDays(1),
      end: _closingDate(closingMonth, card.closingDay),
    );
  }

  final YearMonth closingMonth;

  /// Month of the reports: when the statement is paid.
  final YearMonth accountingMonth;
  final LisbonDate start;
  final LisbonDate end;

  String idFor(String accountId) => '${accountId}_$closingMonth';

  static LisbonDate _closingDate(YearMonth month, int day) =>
      LisbonDate(month.year, month.month, day < month.lengthInDays ? day : month.lengthInDays);
}
