import 'package:castros_contracts/castros_contracts.dart';

/// Why a setup change was refused. The screens turn it into text.
enum SetupIssue {
  openingDateInFuture,
  openingDateAfterTransactions,
  cardTermsMissing,
  creditCardNeedsCardAccount,
  roundUpNotAllowed,
  accountNotFound,
  accountInUse,
  methodInUse,
  systemCategoryLocked,
  thirdPartyNameTaken,
  thirdPartyNotSettled,
  thirdPartyInUse,
  needsConnection,
}

final class SetupException implements Exception {
  const SetupException(this.issue);

  final SetupIssue issue;

  @override
  String toString() => 'SetupException(${issue.name})';
}

/// Rules of accounts, payment methods and categories (RF-FIN-02…07).
abstract final class SetupRules {
  static const defaultClosingDay = 15;
  static const defaultPaymentDay = 16;

  /// Proposed in the wizard for an account without a buffer (docs/07-seed-data.md).
  static const defaultBuffer = Money(50000);

  /// Round Up in the MVP: next euro, ×1 (docs/04-domain/round-up.md).
  static const roundUpStep = Money(100);
  static const roundUpMultiplier = 1;

  static SetupIssue? checkAccount(FinanceAccount account, {required LisbonDate today}) {
    if (account.openingDate.isAfter(today)) return SetupIssue.openingDateInFuture;
    if (account.type == FinanceAccountType.creditCard && account.creditCard == null) return SetupIssue.cardTermsMissing;
    return null;
  }

  static SetupIssue? checkMethod(FinancePaymentMethod method, FinanceAccountType accountType) {
    if (!allowsKind(method.kind, accountType)) return SetupIssue.creditCardNeedsCardAccount;
    if (method.roundUp != null && !allowsRoundUp(accountType)) return SetupIssue.roundUpNotAllowed;
    return null;
  }

  /// Credit card methods only debit credit card accounts (RF-FIN-05).
  static bool allowsKind(FinancePaymentMethodKind kind, FinanceAccountType accountType) =>
      kind != FinancePaymentMethodKind.creditCard || accountType == FinanceAccountType.creditCard;

  static bool allowsRoundUp(FinanceAccountType accountType) =>
      accountType == FinanceAccountType.broker || accountType == FinanceAccountType.checking;

  /// Most natural method for an account, pre-selected in the form.
  static FinancePaymentMethodKind defaultKind(FinanceAccountType accountType) => switch (accountType) {
    FinanceAccountType.cash => FinancePaymentMethodKind.cash,
    FinanceAccountType.creditCard => FinancePaymentMethodKind.creditCard,
    FinanceAccountType.checking || FinanceAccountType.broker => FinancePaymentMethodKind.debitCard,
    _ => FinancePaymentMethodKind.transfer,
  };

  /// Accounts whose cash the Calculadora compares with an operational buffer.
  static bool holdsBuffer(FinanceAccountType type) => switch (type) {
    FinanceAccountType.cash || FinanceAccountType.checking || FinanceAccountType.broker => true,
    _ => false,
  };

  /// Portfolio that collects the Round Up of an account: one per account.
  static String roundUpPortfolioId(String accountId) => 'roundup-$accountId';

  /// The group decides the kind of a category created by the owner. Neutral ones belong to the app.
  static FinanceCategoryKind kindOf(FinanceCategoryGroup group) => switch (group) {
    FinanceCategoryGroup.essentials || FinanceCategoryGroup.lifestyle => FinanceCategoryKind.expense,
    FinanceCategoryGroup.activities => FinanceCategoryKind.activity,
    FinanceCategoryGroup.income => FinanceCategoryKind.income,
    FinanceCategoryGroup.neutral => FinanceCategoryKind.neutral,
  };

  /// Position for a new item at the end of a list.
  static int nextOrder(Iterable<int> orders) => orders.fold(0, (max, order) => order > max ? order : max) + 10;
}
