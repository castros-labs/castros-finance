import 'package:castros_contracts/castros_contracts.dart';

/// A stored card statement with what is calculated from all the statements of the card. The stored
/// status can be behind; this one never is (RF-FIN-32).
final class CardBill {
  const CardBill({
    required this.id,
    required this.statement,
    required this.due,
    required this.status,
    required this.paymentDate,
  });

  final String id;
  final FinanceCardStatement statement;

  /// Still to pay, never negative.
  final Money due;
  final FinanceStatementStatus status;
  final LisbonDate paymentDate;

  bool get isToPay => status == FinanceStatementStatus.closed;

  /// Nothing was ever recorded here, or it all moved to other statements.
  bool get isEmpty => statement.totalCents.isZero && statement.paidCents.isZero;
}

/// Rules of the card statements (docs/04-domain/credit-card-cycle.md; finance-card-statements.json).
abstract final class StatementRules {
  /// What is due in each statement, from the oldest to the newest, and the credit that is left.
  ///
  /// What was paid in excess goes to the oldest debt; a refund or a cashback only to newer
  /// statements. So a purchase that moves to an older statement after it was paid stays paid.
  static (List<Money> dues, Money credit) settle(Iterable<({Money total, Money paid})> statements) {
    var credit = Money.zero;
    var excess = Money.zero;
    final dues = <Money>[];
    for (final (:total, :paid) in statements) {
      final left = total - paid;
      final surplus = _positive(-left);
      final fromPayments = _min(_positive(paid), surplus);
      excess += fromPayments;
      credit += surplus - fromPayments;
      final used = _min(_positive(left), credit);
      credit -= used;
      dues.add(_positive(left) - used);
    }
    for (var i = 0; i < dues.length; i++) {
      final used = _min(dues[i], excess);
      excess -= used;
      dues[i] -= used;
    }
    return (dues, credit + excess);
  }

  /// A payment goes to the oldest statement with debt first; the rest is credit in [openId], the
  /// statement in progress (RF-FIN-30). [dues] goes from the oldest to the newest.
  static Map<String, Money> allocate(Money amount, Iterable<({String id, Money due})> dues, {required String openId}) {
    final payments = <String, Money>{};
    var left = amount;
    for (final (:id, :due) in dues) {
      final pay = _min(left, due);
      if (!pay.isPositive) continue;
      payments[id] = pay;
      left -= pay;
    }
    if (left.isPositive) payments[openId] = (payments[openId] ?? Money.zero) + left;
    return payments;
  }

  static FinanceStatementStatus statusOf({
    required LisbonDate today,
    required LisbonDate periodEnd,
    required Money due,
  }) => !today.isAfter(periodEnd)
      ? FinanceStatementStatus.open
      : due.isPositive
      ? FinanceStatementStatus.closed
      : FinanceStatementStatus.paid;

  /// Day the statement of [accountingMonth] is paid, or the last one of a shorter month.
  static LisbonDate paymentDate(YearMonth accountingMonth, int paymentDay) => LisbonDate(
    accountingMonth.year,
    accountingMonth.month,
    paymentDay < accountingMonth.lengthInDays ? paymentDay : accountingMonth.lengthInDays,
  );

  /// The statements of a card, from the oldest to the newest. [without] takes a payment out first:
  /// the one that is being edited.
  static List<CardBill> billsOf(
    String accountId,
    FinanceCreditCard card,
    Map<String, FinanceCardStatement> statements, {
    required LisbonDate today,
    Map<String, Money> without = const {},
  }) {
    // Same account, so the month at the end of the id gives the order.
    final own = [
      for (final MapEntry(:key, :value) in statements.entries)
        if (value.accountId == accountId) (id: key, value: value),
    ]..sort((a, b) => a.id.compareTo(b.id));
    final (dues, _) = settle([
      for (final (:id, :value) in own) (total: value.totalCents, paid: value.paidCents - (without[id] ?? Money.zero)),
    ]);
    return [
      for (final (index, (:id, :value)) in own.indexed)
        CardBill(
          id: id,
          statement: value,
          due: dues[index],
          status: statusOf(today: today, periodEnd: value.periodEnd, due: dues[index]),
          paymentDate: paymentDate(value.accountingMonth, card.paymentDay),
        ),
    ];
  }

  /// More than 80% of the limit is used (RF-FIN-31).
  static bool isUsageHigh(Money balance, Money limit) => -balance.cents * 100 > limit.cents * 80;

  static Money _min(Money a, Money b) => a.compareTo(b) <= 0 ? a : b;
  static Money _positive(Money value) => value.isNegative ? Money.zero : value;
}
