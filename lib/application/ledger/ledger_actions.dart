import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import '../../domain/bridge/bridge_rules.dart';
import '../../domain/categorization/categorize.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import '../../domain/ledger/round_up.dart';
import '../../domain/ledger/statements.dart';
import '../../domain/ledger/third_party_share.dart';
import '../../domain/ledger/transaction_rules.dart';
import 'ledger_repository.dart';

/// What the owner typed. [methodId] belongs to an expense, [accountId] to the other types.
final class TransactionDraft {
  const TransactionDraft({
    required this.type,
    required this.amount,
    required this.date,
    required this.description,
    this.entityName = '',
    this.issuerNif,
    this.legalName,
    this.methodId,
    this.accountId,
    this.toAccountId,
    this.category = uncategorized,
    this.skipRoundUp = false,
    this.thirdParty,
    this.direction,
    this.notes,
  });

  /// What a stored transaction says, to record it again.
  TransactionDraft.of(FinanceTransaction tx)
    : this(
        type: tx.type,
        amount: tx.amountCents,
        date: tx.transactionDate,
        description: tx.description,
        entityName: tx.entityName ?? '',
        methodId: tx.paymentMethodId,
        accountId: tx.accountId,
        toAccountId: tx.toAccountId,
        category: (categoryId: tx.categoryId, source: tx.categorySource, ruleId: null),
        skipRoundUp: tx.roundUp?.skipped ?? false,
        thirdParty: tx.thirdParty == null ? null : ThirdPartyPart.of(tx.thirdParty!),
        direction: tx.direction,
        notes: tx.notes,
      );

  final FinanceTransactionType type;
  final Money amount;
  final LisbonDate date;

  /// May be empty when there is an entity: its name is stored instead.
  final String description;

  /// Merchant or payer. A name that does not exist yet creates the entity (RF-FIN-11).
  final String entityName;

  /// Read from the receipt: the entity learns it (RF-FIN-80).
  final String? issuerNif;

  /// Name printed on the receipt, kept with the first NIF.
  final String? legalName;
  final String? methodId;
  final String? accountId;
  final String? toAccountId;

  /// Chosen by hand or by the engine.
  final Categorization category;
  final bool skipRoundUp;

  /// "Por conta de" in an expense or income; who the settlement is with, always at 100%.
  final ThirdPartyPart? thirdParty;

  /// Settlements only: money received or paid.
  final FinanceDirection? direction;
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
  DocList<FinanceThirdParty> thirdParties,
});

/// Use cases of the transactions (RF-FIN-09…16, 18…20, 25, 28…30, 35, 36): they check the rules,
/// calculate the effects and write once. A refused change throws [LedgerException].
final class LedgerActions {
  const LedgerActions(this._repository, this._today);

  final LedgerRepository _repository;
  final LisbonDate Function() _today;

  /// Records or edits a transaction and returns it as it was written. [hasReceipt]: a new one starts
  /// already waiting for its receipt, in the same write.
  Doc<FinanceTransaction> save(
    TransactionDraft draft,
    LedgerSetup setup, {
    Doc<FinanceTransaction>? before,
    bool hasReceipt = false,
  }) {
    if (before != null && !TransactionRules.isEditable(before.value)) _refuse(LedgerIssue.readOnly);
    final (built, newStatement, newEntity) = _build(draft, setup, before?.value);
    final tx = hasReceipt ? built.copyWith(receiptPending: true) : built;
    final effects = _effects(tx, setup);
    final Doc<FinanceTransaction> saved;
    if (before == null) {
      final id = _repository.create(
        tx,
        effects,
        newStatement: newStatement,
        newEntity: newEntity,
        learned: newEntity == null ? _learned(draft, tx.entityId, setup) : null,
      );
      saved = Doc(id, tx, pending: true);
    } else {
      final changes = -_effects(before.value, setup) + effects;
      saved = _repository.update(before, tx, changes, newStatement: newStatement, newEntity: newEntity);
    }
    _countHit(draft, tx, before?.value);
    return saved;
  }

  /// The rule that gave the category, if the transaction did not have it already.
  void _countHit(TransactionDraft draft, FinanceTransaction tx, FinanceTransaction? before) {
    final applied = tx.categoryId == draft.category.categoryId && tx.categorySource == draft.category.source;
    if (draft.category.ruleId case final rule? when applied && before?.categoryId != tx.categoryId) {
      _repository.countHit(rule);
    }
  }

  /// A pending transaction starts to count, as it is or as in [draft] (RF-FIN-18). Card month,
  /// statements, Round Up and the part of the other person follow the terms of this moment.
  Doc<FinanceTransaction> confirm(Doc<FinanceTransaction> pending, LedgerSetup setup, {TransactionDraft? draft}) {
    if (!TransactionRules.isPending(pending.value)) _refuse(LedgerIssue.readOnly);
    final wanted = draft ?? TransactionDraft.of(pending.value);
    final (tx, newStatement, newEntity) = _build(wanted, setup, null, origin: pending.value);
    final effects = _effects(tx, setup);
    final saved = _repository.update(pending, tx, effects, newStatement: newStatement, newEntity: newEntity);
    _countHit(wanted, tx, pending.value);
    return saved;
  }

  /// "Desfazer": [confirmed] is what [confirm] returned for [pending].
  void undoConfirm(Doc<FinanceTransaction> confirmed, Doc<FinanceTransaction> pending, LedgerSetup setup) =>
      _repository.update(confirmed, pending.value, -_effects(confirmed.value, setup));

  /// "Saltar este mês": it stays in the history of the recurring transaction, without effects.
  /// Returns what [undoSkip] needs.
  Doc<FinanceTransaction> skip(Doc<FinanceTransaction> pending) {
    if (!TransactionRules.isPending(pending.value)) _refuse(LedgerIssue.readOnly);
    return _setStatus(pending, FinanceTransactionStatus.skipped);
  }

  void undoSkip(Doc<FinanceTransaction> skipped) => _setStatus(skipped, FinanceTransactionStatus.pending);

  /// Between two statuses without effects.
  Doc<FinanceTransaction> _setStatus(Doc<FinanceTransaction> tx, FinanceTransactionStatus status) =>
      _repository.update(tx, tx.value.copyWith(status: status), LedgerEffects.none);

  /// What a recurring transaction repeats, after the checks of a transaction made today. [before] is
  /// the template being changed.
  FinanceRecurringTemplate templateOf(TransactionDraft draft, LedgerSetup setup, {FinanceRecurringTemplate? before}) {
    final (tx, _, newEntity) = _build(draft, setup, null, knownEntity: (before?.entityId, before?.entityName));
    return FinanceRecurringTemplate(
      type: tx.type,
      description: tx.description,
      // A new merchant is created with the first transaction, not before.
      entityId: newEntity == null ? tx.entityId : null,
      entityName: tx.entityName,
      categoryId: tx.categoryId,
      categorySource: tx.categorySource,
      amountCents: tx.amountCents,
      accountId: tx.accountId,
      paymentMethodId: tx.paymentMethodId,
      toAccountId: tx.toAccountId,
      skipRoundUp: draft.skipRoundUp && tx.type == FinanceTransactionType.expense ? true : null,
      thirdParty: tx.thirdParty,
      notes: tx.notes,
    );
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

  /// The only change of a transaction that came from castro's tech (RF-FIN-73): the amount and the
  /// date are corrected there.
  Doc<FinanceTransaction> changeAccount(Doc<FinanceTransaction> tx, String accountId, LedgerSetup setup) {
    if (tx.value.bridgeEventId == null || tx.value.status != FinanceTransactionStatus.confirmed) {
      _refuse(LedgerIssue.readOnly);
    }
    final account = setup.accounts.find(accountId)?.value;
    if (account == null) _refuse(LedgerIssue.accountNotFound);
    if (account.archived) _refuse(LedgerIssue.accountArchived);
    final issue = BridgeRules.check(tx.value.transactionDate, account, today: _today());
    if (issue != null) _refuse(issue);
    final (moved, period) = BridgeRules.moved(tx.value, accountId, account);
    final isNew = period != null && setup.statements.find(moved.statementId) == null;
    return _repository.update(
      tx,
      moved,
      -_effects(tx.value, setup) + _effects(moved, setup),
      newStatement: isNew ? (accountId: accountId, period: period) : null,
    );
  }

  /// Returns what [undoDelete] needs.
  Doc<FinanceTransaction> delete(Doc<FinanceTransaction> tx, LedgerSetup setup) {
    if (tx.value.bridgeEventId != null) _refuse(LedgerIssue.readOnly);
    return _repository.delete(tx, -_effects(tx.value, setup));
  }

  /// "Desfazer": [tx] is what [delete] returned.
  void undoDelete(Doc<FinanceTransaction> tx, LedgerSetup setup) => _repository.restore(tx, _effects(tx.value, setup));

  LedgerEffects _effects(FinanceTransaction tx, LedgerSetup setup) {
    final category = setup.categories.find(tx.categoryId);
    // The kind decides the effects, except for the types that are always neutral.
    if (tx.categoryId != null && category == null && _hasOwnCategory(tx.type)) _refuse(LedgerIssue.categoryNotFound);
    return LedgerEffects.of(tx, category?.value);
  }

  /// The entity with this name, whatever the case and the accents. A name nobody touched keeps the
  /// entity it had, even if it was renamed since.
  (String?, String?, FinanceEntity?) _entity(TransactionDraft draft, LedgerSetup setup, (String?, String?) known) {
    final name = draft.entityName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return (null, null, null);
    if (known.$1 != null && known.$2 == name) return (known.$1, name, null);
    if (findEntity(setup, name) case final found?) return (found.id, found.value.name, null);
    final nif = _newNif(draft, setup);
    final entity = FinanceEntity(
      name: name,
      normalizedName: normalizeText(name),
      nifs: nif == null ? null : [nif],
      legalName: nif == null ? null : draft.legalName,
      schemaVersion: 1,
    );
    return (_repository.newEntityId(), name, entity);
  }

  /// A NIF belongs to one entity only: one that has an entity is moved in the Hub (RF-FIN-85).
  static String? _newNif(TransactionDraft draft, LedgerSetup setup) =>
      findEntityByNif(setup, draft.issuerNif) == null ? draft.issuerNif : null;

  /// What the receipt teaches about an entity that exists.
  static LearnedNif? _learned(TransactionDraft draft, String? entityId, LedgerSetup setup) {
    final nif = _newNif(draft, setup);
    if (entityId == null || nif == null) return null;
    return (nif: nif, legalName: setup.entities.find(entityId)?.value.legalName == null ? draft.legalName : null);
  }

  /// Category that the rules and the history of the merchant give (RF-FIN-21…23).
  static Categorization suggest(
    LedgerSetup setup, {
    required FinanceTransactionType type,
    required String description,
    required String entityName,
    Doc<FinanceEntity>? entity,
  }) => suggestCategory(
    type: type,
    description: description,
    entityName: entityName,
    rules: {for (final rule in setup.rules.docs) rule.id: rule.value},
    categoryKinds: {
      for (final category in setup.categories.docs)
        if (!category.value.archived) category.id: category.value.kind,
    },
    entityId: entity?.id,
    entityStats: entity?.value.categoryStats ?? const {},
  );

  static Doc<FinanceEntity>? findEntity(LedgerSetup setup, String name) {
    final wanted = normalizeText(name);
    return wanted.isEmpty ? null : setup.entities.docs.where((e) => e.value.normalizedName == wanted).firstOrNull;
  }

  static Doc<FinanceEntity>? findEntityByNif(LedgerSetup setup, String? nif) =>
      nif == null ? null : setup.entities.docs.where((entity) => entity.value.nifs?.contains(nif) ?? false).firstOrNull;

  /// [before] had effects, so what did not change keeps what was stored. [origin] is a pending one:
  /// it only gives its links, and everything is calculated now.
  (FinanceTransaction, NewStatement?, FinanceEntity?) _build(
    TransactionDraft draft,
    LedgerSetup setup,
    FinanceTransaction? before, {
    FinanceTransaction? origin,
    (String?, String?)? knownEntity,
  }) {
    final stored = before ?? origin;
    // The type stays: another type is another transaction.
    final type = stored?.type ?? draft.type;
    final (entityId, entityName, newEntity) = _hasOwnCategory(type)
        ? _entity(draft, setup, knownEntity ?? (stored?.entityId, stored?.entityName))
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

    final isSettlement = type == FinanceTransactionType.settlement;
    final direction = isSettlement ? draft.direction ?? before?.direction : before?.direction;
    if (isSettlement) {
      if (direction == null) _refuse(LedgerIssue.directionMissing);
      if (!TransactionRules.allowsSettlement(account.value.type)) _refuse(LedgerIssue.cardSettlement);
    }
    final thirdParty = isTransfer ? null : _thirdParty(draft, setup, before, isSettlement: isSettlement);

    final issue = TransactionRules.checkDate(draft.date, today: _today(), accounts: [account.value, ?toAccount?.value]);
    if (issue != null) _refuse(issue);

    final paidCard = toAccount?.value.creditCard;
    final payments = paidCard == null ? null : allocatePayment(toAccount!, draft.amount, setup, before: before);
    final systemCategory = switch (type) {
      FinanceTransactionType.transfer when paidCard != null => TransactionRules.cardPaymentCategory,
      FinanceTransactionType.transfer => TransactionRules.transferCategory,
      FinanceTransactionType.settlement => TransactionRules.settlementCategory,
      _ => null,
    };
    final categoryId = systemCategory ?? draft.category.categoryId;
    final sameCategory = stored != null && stored.categoryId == categoryId;
    if (categoryId != null && systemCategory == null && !sameCategory) {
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
          ? stored.categorySource
          : systemCategory != null
          ? FinanceCategorySource.manual
          : draft.category.source,
      amountCents: draft.amount,
      accountId: account.id,
      paymentMethodId: method?.id,
      toAccountId: toAccount?.id,
      direction: direction,
      statementId: statementId,
      statementPayments: payments,
      roundUp: isExpense ? _roundUp(draft, method!.value, sameMethod ? before : null) : null,
      thirdParty: thirdParty,
      recurringId: stored?.recurringId,
      warrantyId: stored?.warrantyId,
      receipt: stored?.receipt,
      receiptPending: stored?.receiptPending,
      notes: notes == null || notes.isEmpty ? null : notes,
      schemaVersion: 1,
    );
    return (tx, newStatement, newEntity);
  }

  /// The part of the other person. A settlement is all theirs, and stays with who it was made with.
  static FinanceThirdPartyShare? _thirdParty(
    TransactionDraft draft,
    LedgerSetup setup,
    FinanceTransaction? before, {
    required bool isSettlement,
  }) {
    final knownId = before?.thirdParty?.thirdPartyId;
    final id = isSettlement ? knownId ?? draft.thirdParty?.thirdPartyId : draft.thirdParty?.thirdPartyId;
    if (id == null) return isSettlement ? _refuse(LedgerIssue.thirdPartyNotFound) : null;
    if (id != knownId && setup.thirdParties.find(id) == null) _refuse(LedgerIssue.thirdPartyNotFound);
    final part = isSettlement ? ThirdPartyPart.percent(id, 100) : draft.thirdParty!;
    return part.shareOf(draft.amount) ?? _refuse(LedgerIssue.shareNotPossible);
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
