import 'package:castros_contracts/castros_contracts.dart';

enum LedgerDoc { account, summary, statement, portfolio, thirdParty, entity }

/// One number inside one document. [entry] is the key when [field] is a map (`byCategory`, `byGroup`,
/// `incomeByDay`, `categoryStats`…).
typedef LedgerKey = ({LedgerDoc doc, String id, String field, String? entry});

/// What transactions add to balances and totals: cents (or a count) per number. Effects can be added
/// and reversed, so an edit is `-old + new` and what does not change disappears.
final class LedgerEffects {
  const LedgerEffects._(this.deltas);

  static const none = LedgerEffects._({});

  /// Never holds a zero.
  final Map<LedgerKey, int> deltas;

  bool get isEmpty => deltas.isEmpty;

  LedgerEffects operator +(LedgerEffects other) {
    final sum = {...deltas};
    for (final MapEntry(:key, :value) in other.deltas.entries) {
      sum[key] = (sum[key] ?? 0) + value;
    }
    return LedgerEffects._(sum..removeWhere((_, value) => value == 0));
  }

  LedgerEffects operator -() => LedgerEffects._({for (final MapEntry(:key, :value) in deltas.entries) key: -value});

  /// The effects matrix (docs/04-domain/transactions-and-third-parties.md; finance-effects.json).
  ///
  /// It only reads what is stored in the transaction, so reversing it later gives the exact opposite.
  /// [category] is the document of `categoryId`; its kind and group never change.
  factory LedgerEffects.of(FinanceTransaction tx, FinanceCategory? category) {
    if (tx.status != FinanceTransactionStatus.confirmed || tx.deletedAt?.value != null) return none;

    final amount = tx.amountCents;
    final share = tx.thirdParty?.shareCents ?? Money.zero;
    final own = amount - share;
    final deltas = <LedgerKey, int>{};

    void add(LedgerDoc doc, String id, String field, Money value, [String? entry]) {
      final key = (doc: doc, id: id, field: field, entry: entry);
      deltas[key] = (deltas[key] ?? 0) + value.cents;
    }

    void account(String id, Money value) => add(LedgerDoc.account, id, 'balanceCents', value);
    void summary(String field, Money value, [String? entry]) =>
        add(LedgerDoc.summary, '${tx.accountingMonth}', field, value, entry);
    void statement(Money value) {
      if (tx.statementId case final id?) add(LedgerDoc.statement, id, 'totalCents', value);
    }

    void thirdParty(Money value) {
      if (tx.thirdParty case final party?) add(LedgerDoc.thirdParty, party.thirdPartyId, 'balanceCents', value);
    }

    // A card purchase dated before the month it counts in is there from its first day.
    final isSameMonth = tx.transactionDate.yearMonth == tx.accountingMonth;
    final day = '${isSameMonth ? tx.transactionDate.day : 1}'.padLeft(2, '0');

    void byCategory() {
      if (category == null) return; // "Por categorizar": in the total only.
      summary('byCategory', own, tx.categoryId);
      summary('byGroup', own, category.group.wire);
    }

    switch (tx.type) {
      case FinanceTransactionType.expense when category?.kind == FinanceCategoryKind.neutral:
        account(tx.accountId, -amount);
        summary('neutralCents', amount);
        statement(amount);
      case FinanceTransactionType.expense:
        final roundUp = tx.roundUp?.cents ?? Money.zero;
        account(tx.accountId, -(amount + roundUp));
        if (category?.kind == FinanceCategoryKind.activity) {
          summary('activityOutCents', own);
          summary('activityByDay', -own, day);
        } else {
          summary('expenseCents', own);
          summary('expenseByDay', own, day);
          byCategory();
        }
        summary('neutralCents', share);
        summary('roundUpCents', roundUp);
        summary('investedCents', roundUp);
        if (tx.roundUp case final r?) add(LedgerDoc.portfolio, r.portfolioId, 'contributedCents', roundUp);
        thirdParty(share);
        statement(amount);
      case FinanceTransactionType.income when category?.kind == FinanceCategoryKind.neutral:
        account(tx.accountId, amount);
        summary('neutralCents', amount);
        statement(-amount);
      case FinanceTransactionType.income:
        account(tx.accountId, amount);
        if (category?.kind == FinanceCategoryKind.activity) {
          summary('activityInCents', own);
          summary('activityByDay', own, day);
        } else {
          summary('incomeCents', own);
          summary('incomeByDay', own, day);
          byCategory();
        }
        summary('neutralCents', share);
        thirdParty(-share);
        statement(-amount);
      case FinanceTransactionType.transfer:
        account(tx.accountId, -amount);
        account(tx.toAccountId!, amount);
        summary('neutralCents', amount);
        // Payment of a card, as it was allocated (RF-FIN-30).
        for (final MapEntry(key: id, value: paid) in (tx.statementPayments ?? const {}).entries) {
          add(LedgerDoc.statement, id, 'paidCents', paid);
        }
      case FinanceTransactionType.investment:
        final buy = tx.direction == FinanceDirection.outgoing;
        account(tx.accountId, buy ? -amount : amount);
        if (tx.toAccountId case final to? when buy) account(to, amount);
        summary('neutralCents', amount);
        summary('investedCents', buy ? amount : -amount);
      case FinanceTransactionType.settlement:
        final received = tx.direction == FinanceDirection.incoming;
        account(tx.accountId, received ? amount : -amount);
        summary('neutralCents', amount);
        thirdParty(received ? -amount : amount);
    }
    summary('txCount', const Money(1));
    // The history of the entity (RF-FIN-25): one more transaction in this category.
    final counts = tx.type == FinanceTransactionType.expense || tx.type == FinanceTransactionType.income;
    if (tx.entityId case final id? when counts && category != null && category.kind != FinanceCategoryKind.neutral) {
      add(LedgerDoc.entity, id, 'categoryStats', const Money(1), tx.categoryId);
    }
    return LedgerEffects._(deltas..removeWhere((_, value) => value == 0));
  }
}
