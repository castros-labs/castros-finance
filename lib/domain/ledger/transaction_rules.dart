import 'package:castros_contracts/castros_contracts.dart';

/// Why a transaction was refused. The screens turn it into text.
enum LedgerIssue {
  descriptionMissing,
  dateInFuture,
  dateBeforeOpening,
  methodMissing,
  methodNotFound,
  accountNotFound,
  sameAccount,
  cardTransfer,
  categoryNotFound,
  categoryNotAllowed,
  readOnly,
}

final class LedgerException implements Exception {
  const LedgerException(this.issue);

  final LedgerIssue issue;

  @override
  String toString() => 'LedgerException(${issue.name})';
}

/// Rules of the transactions the owner records (RF-FIN-03, 12, 13, 20, 23).
abstract final class TransactionRules {
  /// System categories of the neutral types.
  static const transferCategory = 'transfer';
  static const cardPaymentCategory = 'cardPayment';

  /// Types with a form. Investments and settlements arrive with their own screens.
  static const recordable = [
    FinanceTransactionType.expense,
    FinanceTransactionType.income,
    FinanceTransactionType.transfer,
  ];

  /// Bridge transactions are corrected in Castro's Tech; pending ones are confirmed, not edited.
  static bool isEditable(FinanceTransaction tx) =>
      tx.bridgeEventId == null && tx.status == FinanceTransactionStatus.confirmed && recordable.contains(tx.type);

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
}
