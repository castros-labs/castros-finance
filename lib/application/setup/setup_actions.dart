import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import '../../domain/ledger/accounting_month.dart';
import '../../domain/setup/setup_rules.dart';
import 'setup_repository.dart';

/// Setup use cases (RF-FIN-01…05, 07, buffers of 08): they check the rules, then write.
/// A refused change throws [SetupException].
final class SetupActions {
  const SetupActions(this._repository, this._today);

  final SetupRepository _repository;
  final LisbonDate Function() _today;

  /// [statements] are the card statements that exist.
  Future<void> saveAccount(
    FinanceAccount account, {
    required DocList<FinanceCardStatement> statements,
    Doc<FinanceAccount>? before,
  }) async {
    _refuse(SetupRules.checkAccount(account, today: _today()));
    // No transaction may be older than the opening date (RF-FIN-03).
    if (before != null &&
        account.openingDate.isAfter(before.value.openingDate) &&
        await _repository.hasTransactionsBefore(before.id, account.openingDate)) {
      throw const SetupException(SetupIssue.openingDateAfterTransactions);
    }
    final id = before?.id ?? _repository.newAccountId();
    final (after, opening) = _withOpeningDebt(id, account, before?.value, statements);
    if (before == null) {
      _repository.createAccount(id, after, opening: opening);
    } else {
      _repository.updateAccount(before, after, opening: opening);
    }
  }

  /// The opening debt of a card is part of the statement of its opening date (RF-FIN-29). It stays
  /// there when only the closing day changes, like the purchases.
  static (FinanceAccount, OpeningDebt?) _withOpeningDebt(
    String id,
    FinanceAccount account,
    FinanceAccount? before,
    DocList<FinanceCardStatement> statements,
  ) {
    final card = account.creditCard;
    if (card == null) return (account, null);
    final oldId = before?.creditCard?.openingStatementId;
    final debt = -account.openingBalanceCents;
    final keeps = oldId != null && before!.openingDate == account.openingDate;
    final period = debt.isZero || keeps ? null : CardStatement.of(account.openingDate, card);
    final newId = debt.isZero ? null : period?.idFor(id) ?? oldId;

    final totals = <String, Money>{};
    void add(String statement, Money cents) => totals[statement] = (totals[statement] ?? Money.zero) + cents;
    if (oldId != null) add(oldId, before!.openingBalanceCents);
    if (newId != null) add(newId, debt);
    totals.removeWhere((_, cents) => cents.isZero);
    return (
      account.copyWith(creditCard: card.copyWith(openingStatementId: newId)),
      (
        totals: totals,
        newStatement: period != null && statements.find(newId) == null ? (accountId: id, period: period) : null,
      ),
    );
  }

  void setAccountArchived(Doc<FinanceAccount> account, {required bool archived}) =>
      _repository.updateAccount(account, account.value.copyWith(archived: archived));

  void setBuffer(Doc<FinanceAccount> account, Money? buffer) =>
      _repository.updateAccount(account, account.value.copyWith(operationalBufferCents: buffer));

  /// Only an account that nothing refers to can be deleted; the others are archived (RF-FIN-04).
  Future<void> deleteAccount(String id, {required DocList<FinanceCardStatement> statements}) async {
    if (await _repository.isAccountInUse(id)) throw const SetupException(SetupIssue.accountInUse);
    _repository.deleteAccount(
      id,
      statements: [
        for (final statement in statements.docs)
          if (statement.value.accountId == id) statement.id,
      ],
    );
  }

  void saveMethod(
    FinancePaymentMethod method, {
    required DocList<FinanceAccount> accounts,
    required bool makeDefault,
    Doc<FinancePaymentMethod>? before,
  }) {
    final account = accounts.find(method.accountId);
    if (account == null) throw const SetupException(SetupIssue.accountNotFound);
    _refuse(SetupRules.checkMethod(method, account.value.type));
    final id = before?.id ?? _repository.newMethodId();
    _repository.saveMethod(
      id,
      method,
      before: before?.value,
      // Only for a new destination: a portfolio the owner renamed later keeps its name.
      roundUpPortfolio:
          method.roundUp == null ||
              method.roundUp!.destinationPortfolioId == before?.value.roundUp?.destinationPortfolioId
          ? null
          : (
              SetupRules.roundUpPortfolioId(account.id),
              FinancePortfolio(
                name: _limit('Round Up ${account.value.name}'),
                platformLabel: account.value.institution ?? account.value.name,
                accountId: account.id,
                kind: FinancePortfolioKind.roundUp,
                archived: false,
                schemaVersion: 1,
              ),
            ),
    );
    if (makeDefault) _repository.setDefaultMethod(id);
  }

  void setMethodArchived(Doc<FinancePaymentMethod> method, {required bool archived, required bool isDefault}) {
    _repository.saveMethod(method.id, method.value.copyWith(archived: archived), before: method.value);
    if (archived && isDefault) _repository.setDefaultMethod(null);
  }

  Future<void> deleteMethod(String id, {required bool isDefault}) async {
    if (await _repository.isMethodInUse(id)) throw const SetupException(SetupIssue.methodInUse);
    _repository.deleteMethod(id);
    if (isDefault) _repository.setDefaultMethod(null);
  }

  void setDefaultMethod(String id) => _repository.setDefaultMethod(id);

  void setFundingAccount(String key, String accountId) => _repository.setFundingAccount(key, accountId);

  /// Creates the initial categories that do not exist yet. It asks the server first: from the cache
  /// alone, a renamed category could be missing and would get its original name back.
  Future<int> createInitialCategories() async {
    final existing = await _repository.categoryIdsOnServer();
    final missing = {
      for (final MapEntry(:key, :value) in financeCategoriesSeed.entries)
        if (!existing.contains(key)) key: value,
    };
    if (missing.isNotEmpty) _repository.createCategories(missing);
    return missing.length;
  }

  void createCategory(FinanceCategory category) {
    if (category.system) throw const SetupException(SetupIssue.systemCategoryLocked);
    _repository.createCategories({_repository.newCategoryId(): category});
  }

  /// Name, icon and archived. The group and the kind stay: past summaries were counted with them.
  void updateCategory(Doc<FinanceCategory> before, {String? name, String? icon, bool? archived}) {
    if (before.value.system && (archived ?? false)) throw const SetupException(SetupIssue.systemCategoryLocked);
    _repository.updateCategory(before, before.value.copyWith(name: name, icon: icon, archived: archived));
  }

  void reorderAccounts(List<String> ids) => _repository.reorderAccounts(ids);
  void reorderMethods(List<String> ids) => _repository.reorderMethods(ids);
  void reorderCategories(List<String> ids) => _repository.reorderCategories(ids);

  void completeOnboarding() => _repository.completeOnboarding();

  static void _refuse(SetupIssue? issue) {
    if (issue != null) throw SetupException(issue);
  }

  /// Contract limit of a name: 60 characters.
  static String _limit(String text) => String.fromCharCodes(text.runes.take(60));
}
