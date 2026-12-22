import 'package:castros_contracts/castros_contracts.dart';

import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import '../../domain/ledger/round_up.dart';
import '../../domain/ledger/transaction_rules.dart';
import '../doc.dart';
import 'ledger_repository.dart';

/// What the owner typed. [methodId] belongs to an expense, [accountId] to the other types.
final class TransactionDraft {
  const TransactionDraft({
    required this.type,
    required this.amount,
    required this.date,
    required this.description,
    this.methodId,
    this.accountId,
    this.toAccountId,
    this.categoryId,
    this.skipRoundUp = false,
    this.notes,
  });

  final FinanceTransactionType type;
  final Money amount;
  final LisbonDate date;
  final String description;
  final String? methodId;
  final String? accountId;
  final String? toAccountId;
  final String? categoryId;
  final bool skipRoundUp;
  final String? notes;
}

/// The setup documents a transaction depends on.
typedef LedgerSetup = ({
  DocList<FinanceAccount> accounts,
  DocList<FinancePaymentMethod> methods,
  DocList<FinanceCategory> categories,
});

/// Use cases of the transactions (RF-FIN-10, 12…14, 19, 20, 28, 35, 36): they check the rules,
/// calculate the effects and write once. A refused change throws [LedgerException].
final class LedgerActions {
  const LedgerActions(this._repository, this._today);

  final LedgerRepository _repository;
  final LisbonDate Function() _today;

  /// Records or edits a transaction and returns it as it was written.
  FinanceTransaction save(TransactionDraft draft, LedgerSetup setup, {Doc<FinanceTransaction>? before}) {
    if (before != null && !TransactionRules.isEditable(before.value)) _refuse(LedgerIssue.readOnly);
    final (tx, statement) = _build(draft, setup, before?.value);
    final effects = _effects(tx, setup);
    if (before == null) {
      _repository.create(tx, effects, statement: statement);
    } else {
      _repository.update(before, tx, -_effects(before.value, setup) + effects, statement: statement);
    }
    return tx;
  }

  void delete(Doc<FinanceTransaction> tx, LedgerSetup setup) {
    if (tx.value.bridgeEventId != null) _refuse(LedgerIssue.readOnly);
    _repository.delete(tx.id, -_effects(tx.value, setup));
  }

  /// "Desfazer": [tx] is the document as it was before [delete].
  void undoDelete(Doc<FinanceTransaction> tx, LedgerSetup setup) =>
      _repository.restore(tx.id, _effects(tx.value, setup));

  LedgerEffects _effects(FinanceTransaction tx, LedgerSetup setup) {
    final category = setup.categories.find(tx.categoryId);
    // The kind decides the effects, except for the types that are always neutral.
    if (tx.categoryId != null && category == null && _hasOwnCategory(tx.type)) _refuse(LedgerIssue.categoryNotFound);
    return LedgerEffects.of(tx, category?.value);
  }

  (FinanceTransaction, CardStatement?) _build(TransactionDraft draft, LedgerSetup setup, FinanceTransaction? before) {
    // The type stays: another type is another transaction.
    final type = before?.type ?? draft.type;
    final description = draft.description.trim();
    if (description.isEmpty) _refuse(LedgerIssue.descriptionMissing);

    // An expense is paid with a method, which names the account. A method that moved to another
    // account later does not move the expenses it already paid.
    final isExpense = type == FinanceTransactionType.expense;
    final method = isExpense ? setup.methods.find(draft.methodId) : null;
    if (isExpense && draft.methodId == null) _refuse(LedgerIssue.methodMissing);
    if (isExpense && method == null) _refuse(LedgerIssue.methodNotFound);
    final sameMethod = before != null && method != null && before.paymentMethodId == method.id;
    final account = setup.accounts.find(
      isExpense ? (sameMethod ? before.accountId : method!.value.accountId) : draft.accountId,
    );
    if (account == null) _refuse(LedgerIssue.accountNotFound);

    final isTransfer = type == FinanceTransactionType.transfer;
    final toAccount = isTransfer ? setup.accounts.find(draft.toAccountId) : null;
    if (isTransfer) {
      if (toAccount == null) _refuse(LedgerIssue.accountNotFound);
      if (toAccount.id == account.id) _refuse(LedgerIssue.sameAccount);
      if (!TransactionRules.allowsTransfer(account.value.type) ||
          !TransactionRules.allowsTransfer(toAccount.value.type)) {
        _refuse(LedgerIssue.cardTransfer);
      }
    }

    final issue = TransactionRules.checkDate(draft.date, today: _today(), accounts: [account.value, ?toAccount?.value]);
    if (issue != null) _refuse(issue);

    final categoryId = isTransfer ? TransactionRules.transferCategory : draft.categoryId;
    final sameCategory = before != null && before.categoryId == categoryId;
    if (categoryId != null && !isTransfer && !sameCategory) {
      final category = setup.categories.find(categoryId);
      if (category == null) _refuse(LedgerIssue.categoryNotFound);
      if (!TransactionRules.allowsCategory(type, category.value.kind)) _refuse(LedgerIssue.categoryNotAllowed);
    }

    // Month and statement are kept unless the date or the account changed, so new card terms never
    // move what is already recorded.
    final sameMonth = before != null && before.transactionDate == draft.date && before.accountId == account.id;
    final statement = sameMonth
        ? null
        : switch (account.value.creditCard) {
            final card? => CardStatement.of(draft.date, card),
            null => null,
          };
    final month = sameMonth ? before.accountingMonth : statement?.accountingMonth ?? draft.date.yearMonth;
    final statementId = sameMonth ? before.statementId : statement?.idFor(account.id);

    final party = before?.thirdParty;
    final notes = draft.notes?.trim();
    final tx = FinanceTransaction(
      type: type,
      status: FinanceTransactionStatus.confirmed,
      transactionDate: draft.date,
      accountingMonth: month,
      description: description,
      entityId: before?.entityId,
      entityName: before?.entityName,
      categoryId: categoryId,
      categorySource: sameCategory
          ? before.categorySource
          : categoryId == null
          ? FinanceCategorySource.uncategorized
          : FinanceCategorySource.manual,
      amountCents: draft.amount,
      accountId: account.id,
      paymentMethodId: method?.id,
      toAccountId: toAccount?.id,
      statementId: statementId,
      roundUp: isExpense ? _roundUp(draft, method!.value, sameMethod ? before : null) : null,
      thirdParty: party?.copyWith(shareCents: draft.amount.ratio(party.sharePct, 100)),
      recurringId: before?.recurringId,
      warrantyId: before?.warrantyId,
      receipt: before?.receipt,
      receiptPending: before?.receiptPending,
      notes: notes == null || notes.isEmpty ? null : notes,
      schemaVersion: 1,
    );
    return (tx, statement);
  }

  /// Nothing changed that decides the Round Up → what was applied stays, even if the terms of the
  /// method are different now.
  FinanceTransactionRoundUp? _roundUp(TransactionDraft draft, FinancePaymentMethod method, FinanceTransaction? before) {
    if (before != null &&
        before.amountCents == draft.amount &&
        (before.roundUp?.skipped ?? false) == draft.skipRoundUp) {
      return before.roundUp;
    }
    final terms = method.roundUp;
    if (terms == null || !terms.enabled) return null;
    return FinanceTransactionRoundUp(
      cents: roundUpOf(draft.amount, FinanceTransactionType.expense, terms, skipped: draft.skipRoundUp),
      skipped: draft.skipRoundUp,
      portfolioId: terms.destinationPortfolioId,
    );
  }

  static bool _hasOwnCategory(FinanceTransactionType type) =>
      type == FinanceTransactionType.expense || type == FinanceTransactionType.income;

  static Never _refuse(LedgerIssue issue) => throw LedgerException(issue);
}
