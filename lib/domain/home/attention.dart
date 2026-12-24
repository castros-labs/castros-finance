import 'package:castros_contracts/castros_contracts.dart';

import '../ledger/statements.dart';
import '../recurring/recurring_rules.dart';

/// Statements of a card that is not archived.
typedef CardBills = ({String accountId, String name, List<CardBill> bills});

enum UpcomingKind { cardPayment, recurring }

/// Something of the next days. [amount] is null when it changes every month.
typedef Upcoming = ({UpcomingKind kind, String id, String name, LisbonDate date, Money? amount});

/// "Atenção": what comes after today. What is due today or late has its own place there.
abstract final class Attention {
  static const days = 7;

  /// Payments of the statements in progress and recurring transactions, by date.
  static List<Upcoming> upcoming({
    required LisbonDate today,
    required Iterable<CardBills> cards,
    required Iterable<({String id, FinanceRecurring value})> recurring,
  }) {
    final until = today.addDays(days);
    final items = <Upcoming>[
      for (final card in cards)
        for (final bill in card.bills)
          if (bill.status == FinanceStatementStatus.open && bill.due.isPositive && !bill.paymentDate.isAfter(until))
            (
              kind: UpcomingKind.cardPayment,
              id: card.accountId,
              name: 'Extrato ${card.name}',
              date: bill.paymentDate,
              amount: bill.due,
            ),
      for (final (:id, :value) in recurring)
        for (final date in RecurringRules.datesUntil(value, until))
          if (date.isAfter(today))
            (
              kind: UpcomingKind.recurring,
              id: id,
              name: value.template.entityName ?? value.template.description,
              date: date,
              amount: value.variableAmount ? null : value.template.amountCents,
            ),
    ];
    return items..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.name.compareTo(b.name);
    });
  }
}
