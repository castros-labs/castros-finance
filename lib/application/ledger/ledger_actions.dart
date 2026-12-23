import 'package:castros_contracts/castros_contracts.dart';

import '../../domain/categorization/categorize.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import '../../domain/ledger/round_up.dart';
import '../../domain/ledger/statements.dart';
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
    this.entityName = '',
    this.methodId,
    this.accountId,
    this.toAccountId,
    this.category = uncategorized,
    this.skipRoundUp = false,
    this.notes,
  });

  final FinanceTransactionType type;
  final Money amount;
  final LisbonDate date;

  /// May be empty when there is an entity: its name is stored instead.
  final String description;

  /// Merchant or payer. A name that does not exist yet creates the entity (RF-FIN-11).
  final String entityName;
  final String? methodId;
  final String? accountId;
  final String? toAccountId;

  /// Chosen by hand or by the engine.
  final Categorization category;
  final bool skipRoundUp;
  final String? notes;
}

/// The documents a transaction depends on. The entities come with the latest used first.
typedef LedgerSetup = ({
  DocList<FinanceAccount> accounts,
  DocList<FinancePaymentMethod> methods,
  DocList<FinanceCategory> categories,
  DocList<FinanceEntity> entities,
  DocList<FinanceCategoryRule> rules,
  DocList<FinanceCardStatement> statements,
});

/// Use cases of the transactions (RF-FIN-09…14, 19, 20, 25, 28…30, 35, 36): they check the rules,
/// calculate the effects and write once. A refused change throws [LedgerException].
final class LedgerActions {
  const LedgerActions(this._repository, this._today);

  final LedgerRepository _repository;
  final LisbonDate Function() _today;

  /// Records or edits a transaction and returns it as it was written.
  Doc<FinanceTransaction> save(TransactionDraft draft, LedgerSetup setup, {Doc<FinanceTransaction>? before}) {
    if (before != null && !TransactionRules.isEditable(before.value)) _refuse(LedgerIssue.readOnly);
    final (tx, newStatement, newEntity) = _build(draft, setup, before?.value);
    final effects = _effects(tx, setup);
    final String id;
    if (before == null) {
      id = _repository.create(tx, effects, newStatement: newStatement, newEntity: newEntity);
    } else {
      id = before.id;
      final changes = -_effects(before.value, setup) + effects;
      _repository.update(before, tx, changes, newStatement: newStatement, newEntity: newEntity);
    }
    final applied = tx.categoryId == draft.category.categoryId && tx.categorySource == draft.category.source;
    if (draft.category.ruleId case final rule? when applied && before?.value.categoryId != tx.categoryId) {
      _repository.countHit(rule);
    }
    return Doc(id, tx, pending: true);
  }

  /// How a payment of [amount] to a card is split among its statements (RF-FIN-30). An edit that
  /// changes neither the amount nor the card keeps what was stored.
  Map<String, Money> allocatePayment(
    Doc<FinanceAccount> cardAccount,
    Money amount,
    LedgerSetup setup, {
    FinanceTransaction? before,
  }) {
    final stored = before?.statementPayments;
    if (stored != null && before!.toAccountId == cardAccount.id && before.amountCents == amount) return stored;
    final card = cardAccount.value.creditCard!;
    final bills = StatementRules.billsOf(
      cardAccount.id,
      card,
      {for (final statement in setup.statements.docs) statement.id: statement.value},
      today: _today(),
      without: stored ?? const {},
    );
    return StatementRules.allocate(
      amount,
      bills.map((bill) => (id: bill.id, due: bill.due)),
      openId: CardStatement.of(_today(), card).idFor(cardAccount.id),
    );
  }

  /// The stored status follows the calculated one, so that the Hub can read it (RF-FIN-32).
  void updateStatementStatus(Map<String, FinanceStatementStatus> statuses) {
    if (statuses.isNotEmpty) _repository.updateStatementStatus(statuses);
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

  /// The entity with this name, whatever the case and the accents. A name nobody touched keeps the
  /// entity it had, even if it was renamed since.
  (String?, String?, FinanceEntity?) _entity(TransactionDraft draft, LedgerSetup setup, FinanceTransaction? before) {
    final name = draft.entityName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return (null, null, null);
    if (before?.entityId != null && before!.entityName == name) return (before.entityId, name, null);
    if (findEntity(setup, name) case final known?) return (known.id, known.value.name, null);
    final entity = FinanceEntity(name: name, normalizedName: normalizeText(name), schemaVersion: 1);
    return (_repository.newEntityId(), name, entity);
  }

  static Doc<FinanceEntity>? findEntity(LedgerSetup setup, String name) {
    final wanted = normalizeText(name);
    return wanted.isEmpty ? null : setup.entities.docs.where((e) => e.value.normalizedName == wanted).firstOrNull;
  }

  (FinanceTransaction, NewStatement?, FinanceEntity?) _build(
    TransactionDraft draft,
    LedgerSetup setup,
    FinanceTransaction? before,
  ) {
    // The type stays: another type is another transaction.
    final type = before?.type ?? draft.type;
    final (entityId, entityName, newEntity) = _hasOwnCategory(type)
        ? _entity(draft, setup, before)
        : (null, null, null);
    final typed = draft.description.trim();
    final description = typed.isEmpty ? entityName ?? '' : typed;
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
      if (!TransactionRules.allowsTransferFrom(account.value.type)) _refuse(LedgerIssue.cardTransfer);
    }

    final issue = TransactionRules.checkDate(draft.date, today: _today(), accounts: [account.value, ?toAccount?.value]);
    if (issue != null) _refuse(issue);

    final paidCard = toAccount?.value.creditCard;
    final payments = paidCard == null ? null : allocatePayment(toAccount!, draft.amount, setup, before: before);
    final categoryId = isTransfer
        ? (paidCard == null ? TransactionRules.transferCategory : TransactionRules.cardPaymentCategory)
        : draft.category.categoryId;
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

    // A payment may leave credit in a statement in progress that has nothing yet.
    final period = paidCard == null ? statement : CardStatement.of(_today(), paidCard);
    final owner = paidCard == null ? account.id : toAccount!.id;
    final periodId = period?.idFor(owner);
    final isUsed = paidCard == null || payments!.containsKey(periodId);
    final newStatement = period != null && isUsed && setup.statements.find(periodId) == null
        ? (accountId: owner, period: period)
        : null;

    final party = before?.thirdParty;
    final notes = draft.notes?.trim();
    final tx = FinanceTransaction(
      type: type,
      status: FinanceTransactionStatus.confirmed,
      transactionDate: draft.date,
      accountingMonth: month,
      description: description,
      entityId: entityId,
      entityName: entityName,
      categoryId: categoryId,
      categorySource: sameCategory
          ? before.categorySource
          : isTransfer
          ? FinanceCategorySource.manual
          : draft.category.source,
      amountCents: draft.amount,
      accountId: account.id,
      paymentMethodId: method?.id,
      toAccountId: toAccount?.id,
      statementId: statementId,
      statementPayments: payments,
      roundUp: isExpense ? _roundUp(draft, method!.value, sameMethod ? before : null) : null,
      thirdParty: party?.copyWith(shareCents: draft.amount.ratio(party.sharePct, 100)),
      recurringId: before?.recurringId,
      warrantyId: before?.warrantyId,
      receipt: before?.receipt,
      receiptPending: before?.receiptPending,
      notes: notes == null || notes.isEmpty ? null : notes,
      schemaVersion: 1,
    );
    return (tx, newStatement, newEntity);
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
