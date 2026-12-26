import 'package:castros_contracts/castros_contracts.dart';

/// Why a transaction was refused. The screens turn it into text.
enum LedgerIssue {
  descriptionMissing,
  dateInFuture,
  dateBeforeOpening,
  methodMissing,
  methodNotFound,
  accountNotFound,
  accountArchived,
  sameAccount,
  cardTransfer,
  categoryNotFound,
  categoryNotAllowed,
  thirdPartyNotFound,
  shareNotPossible,
  directionMissing,
  cardSettlement,
  recurringEnded,
  bridgeChanged,
  bridgeAnswered,
  readOnly,
}

final class LedgerException implements Exception {
  const LedgerException(this.issue);

  final LedgerIssue issue;

  @override
  String toString() => 'LedgerException(${issue.name})';
}

/// Rules of the transactions the owner records (RF-FIN-03, 12, 13, 15, 16, 20, 23).
abstract final class TransactionRules {
  /// System categories of the neutral types.
  static const transferCategory = 'transfer';
  static const cardPaymentCategory = 'cardPayment';
  static const settlementCategory = 'thirdPartySettlement';

  /// Types of the form of the transactions. A settlement has its own; investments arrive later.
  static const recordable = [
    FinanceTransactionType.expense,
    FinanceTransactionType.income,
    FinanceTransactionType.transfer,
  ];

  /// Bridge transactions are corrected in castro's tech, except their account; pending ones are
  /// confirmed, not edited.
  static bool isEditable(FinanceTransaction tx) =>
      tx.bridgeEventId == null &&
      tx.status == FinanceTransactionStatus.confirmed &&
      tx.type != FinanceTransactionType.investment;

  /// Waiting to be confirmed or skipped (RF-FIN-18).
  static bool isPending(FinanceTransaction tx) =>
      tx.bridgeEventId == null && tx.status == FinanceTransactionStatus.pending && recordable.contains(tx.type);

  /// Categories the owner can choose for a type. Neutral ones belong to the app.
  static bool allowsCategory(FinanceTransactionType type, FinanceCategoryKind kind) => switch (type) {
    FinanceTransactionType.expense => kind == FinanceCategoryKind.expense || kind == FinanceCategoryKind.activity,
    FinanceTransactionType.income => kind == FinanceCategoryKind.income || kind == FinanceCategoryKind.activity,
    _ => false,
  };

  static LedgerIssue? checkDate(
    LisbonDate date, {
    required LisbonDate today,
    required Iterable<FinanceAccount> accounts,
  }) {
    if (date.isAfter(today)) return LedgerIssue.dateInFuture;
    if (accounts.any((account) => date.isBefore(account.openingDate))) return LedgerIssue.dateBeforeOpening;
    return null;
  }

  /// Money goes to a card (a payment), never out of it: that would be a loan with its own fees.
  static bool allowsTransferFrom(FinanceAccountType type) => type != FinanceAccountType.creditCard;

  /// A settlement in a card would be a loan too, or a payment that no statement knows about.
  static bool allowsSettlement(FinanceAccountType type) => type != FinanceAccountType.creditCard;
}
