import 'package:castros_contracts/castros_contracts.dart';

import '../ledger/accounting_month.dart';
import '../ledger/transaction_rules.dart';

/// The event that a reversal takes back. [accountId] is where its transaction is now; null when it
/// was ignored.
typedef BridgeOriginal = ({BridgeEventStatus status, String? accountId});

/// Money of the repairs that went through a personal account (RF-HUB-20…22, finance-bridge.json).
/// It moves balances and never counts as income or expense: its category is neutral.
abstract final class BridgeRules {
  static const categoryId = 'castrosTech';

  /// Where money comes from or goes to until the owner changes the list in castro's tech.
  static const defaultFundingKeys = ['cash', 'checking'];

  /// One event, one transaction: the same id on every device.
  static String transactionId(String eventId) => 'bridge-$eventId';

  /// Whether the owner would confirm the same. The number of a work order may change by itself.
  static bool isSame(BridgeEvent a, BridgeEvent b) =>
      a.kind == b.kind &&
      a.direction == b.direction &&
      a.amountCents == b.amountCents &&
      a.occurredOn == b.occurredOn &&
      a.fundingKey == b.fundingKey &&
      a.reversesEventId == b.reversesEventId;

  /// The account of an event, or null when the owner has to choose it. A reversal goes to where the
  /// money is, whatever the account of its funding key is today.
  static String? accountOf(
    BridgeEvent event, {
    required Map<String, String> fundingKeyMap,
    required FinanceAccount? Function(String id) findAccount,
    BridgeOriginal? original,
  }) {
    if (fixedAccountOf(event, original) case final id?) return id;
    final id = fundingKeyMap[event.fundingKey];
    final account = id == null ? null : findAccount(id);
    return account == null || account.archived ? null : id;
  }

  /// The only account a reversal may use.
  static String? fixedAccountOf(BridgeEvent event, BridgeOriginal? original) =>
      event.kind == BridgeEventKind.reversal ? original?.accountId : null;

  static LedgerIssue? check(LisbonDate date, FinanceAccount account, {required LisbonDate today}) =>
      TransactionRules.checkDate(date, today: today, accounts: [account]);

  /// What confirming [event] writes, and the period of its statement when the account is a card.
  static (FinanceTransaction, CardStatement?) entryOf(BridgeEvent event, String accountId, FinanceAccount account) =>
      moved(
        FinanceTransaction(
          type: event.direction == BridgeEventDirection.moneyIn
              ? FinanceTransactionType.income
              : FinanceTransactionType.expense,
          status: FinanceTransactionStatus.confirmed,
          transactionDate: event.occurredOn,
          accountingMonth: event.occurredOn.yearMonth,
          description: event.description,
          categoryId: categoryId,
          categorySource: FinanceCategorySource.manual,
          amountCents: event.amountCents,
          accountId: accountId,
          bridgeEventId: event.eventId,
          schemaVersion: 1,
        ),
        accountId,
        account,
      );

  /// The same money in another account. In a card, it follows its statement and its month.
  static (FinanceTransaction, CardStatement?) moved(FinanceTransaction tx, String accountId, FinanceAccount account) {
    final statement = switch (account.creditCard) {
      final card? => CardStatement.of(tx.transactionDate, card),
      null => null,
    };
    final entry = tx.copyWith(
      accountId: accountId,
      accountingMonth: statement?.accountingMonth ?? tx.transactionDate.yearMonth,
      statementId: statement?.idFor(accountId),
    );
    return (entry, statement);
  }
}
