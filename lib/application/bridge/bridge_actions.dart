import 'package:castros_contracts/castros_contracts.dart';

import '../../domain/bridge/bridge_rules.dart';
import '../../domain/ledger/transaction_rules.dart';
import '../ledger/ledger_actions.dart';
import 'bridge_repository.dart';

/// An event waiting for the owner, as the screens show it.
typedef BridgeItem = ({
  BridgeEvent event,

  /// Null when the owner has to choose.
  String? accountId,

  /// Why [accountId] cannot be used.
  LedgerIssue? issue,

  /// A reversal goes to the account where the money is.
  bool isAccountFixed,

  /// What it reverses was ignored, so there may be nothing to take back.
  bool reversesIgnored,

  /// A reversal whose original is still being read cannot be confirmed yet.
  bool isReady,
});

/// Use cases of the money that comes from castro's tech (RF-FIN-72, 73, RF-HUB-20).
final class BridgeActions {
  const BridgeActions(this._repository, this._today);

  final BridgeRepository _repository;
  final LisbonDate Function() _today;

  /// Only with a connection: two phones, or castro's tech changing the amount meanwhile, never count
  /// it twice or with the old amount.
  Future<FinanceTransaction> confirm(
    BridgeEvent seen,
    String accountId,
    LedgerSetup setup, {
    bool remember = false,
  }) async {
    final category = setup.categories.find(BridgeRules.categoryId);
    if (category == null) throw const LedgerException(LedgerIssue.categoryNotFound);
    return _repository.confirm(seen, accountId, category: category.value, today: _today(), remember: remember);
  }

  /// For what the owner had already recorded by hand. It cannot be taken back.
  Future<void> dismiss(BridgeEvent seen) => _repository.dismiss(seen);

  static BridgeItem itemOf(
    BridgeEvent event, {
    required LedgerSetup setup,
    required Map<String, String> fundingKeyMap,
    required LisbonDate today,
    BridgeOriginal? original,
  }) {
    final accountId = BridgeRules.accountOf(
      event,
      fundingKeyMap: fundingKeyMap,
      findAccount: (id) => setup.accounts.find(id)?.value,
      original: original,
    );
    final account = setup.accounts.find(accountId)?.value;
    return (
      event: event,
      accountId: accountId,
      issue: account == null ? null : BridgeRules.check(event.occurredOn, account, today: today),
      isAccountFixed: BridgeRules.fixedAccountOf(event, original) != null,
      reversesIgnored: original?.status == BridgeEventStatus.dismissed,
      isReady: event.kind != BridgeEventKind.reversal || original != null,
    );
  }
}
