import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import '../../domain/ledger/accounting_month.dart';

/// Cents to add to `totalCents` of each statement, and the one that does not exist yet.
typedef OpeningDebt = ({Map<String, Money> totals, NewStatement? newStatement});

/// Settings, accounts, payment methods and categories.
///
/// Writes are applied to the local cache at once and reach the server when there is a connection, so
/// they return nothing to wait for. A write the server refuses later shows up in `writeErrorsProvider`.
abstract interface class SetupRepository {
  Stream<Doc<FinanceSettings>> watchSettings();
  Stream<DocList<FinanceAccount>> watchAccounts();
  Stream<DocList<FinancePaymentMethod>> watchMethods();
  Stream<DocList<FinanceCategory>> watchCategories();
  Stream<DocList<FinancePortfolio>> watchPortfolios();

  String newAccountId();
  String newMethodId();
  String newCategoryId();

  /// [opening] is what the opening debt of a card adds to its statements.
  void createAccount(String id, FinanceAccount account, {OpeningDebt? opening});

  /// Writes the changed fields. A new opening balance moves the current balance by the difference.
  void updateAccount(Doc<FinanceAccount> before, FinanceAccount after, {OpeningDebt? opening});

  /// Together with its [statements], which are empty but for the opening debt.
  void deleteAccount(String id, {Iterable<String> statements});

  /// Creates ([before] null) or updates a method. [roundUpPortfolio] is created if it does not exist.
  void saveMethod(
    String id,
    FinancePaymentMethod method, {
    FinancePaymentMethod? before,
    (String id, FinancePortfolio portfolio)? roundUpPortfolio,
  });
  void deleteMethod(String id);
  void setDefaultMethod(String? id);

  /// The account of a funding key of castro's tech.
  void setFundingAccount(String key, String accountId);

  void createCategories(Map<String, FinanceCategory> categories);
  void updateCategory(Doc<FinanceCategory> before, FinanceCategory after);

  void reorderAccounts(List<String> ids);
  void reorderMethods(List<String> ids);
  void reorderCategories(List<String> ids);

  void completeOnboarding();

  // These ask the server and throw SetupException(needsConnection) without a connection.
  Future<bool> isAccountInUse(String id);
  Future<bool> hasTransactionsBefore(String accountId, LisbonDate date);
  Future<bool> isMethodInUse(String id);
  Future<Set<String>> categoryIdsOnServer();
}
