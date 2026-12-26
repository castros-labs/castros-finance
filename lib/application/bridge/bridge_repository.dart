import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

/// `bridge/main/events`: written by castro's tech, answered here (castros-hub docs/04-flows/seq-bridge.md).
abstract interface class BridgeRepository {
  /// Events waiting for the owner, oldest first.
  Stream<DocList<BridgeEvent>> watchPending();

  /// Null when it does not exist.
  Stream<BridgeEvent?> watchEvent(String id);

  /// On the server, all or nothing: the transaction, its effects and the event. [seen] is what the
  /// owner saw; if it is different now, nothing is written. [remember]: the account of its funding
  /// key from now on. Returns the transaction, also when another device had confirmed it.
  ///
  /// Throws LedgerException, or SetupException(needsConnection) without a connection.
  Future<FinanceTransaction> confirm(
    BridgeEvent seen,
    String accountId, {
    required FinanceCategory category,
    required LisbonDate today,
    required bool remember,
  });

  /// "Ignorar", with the same guarantees.
  Future<void> dismiss(BridgeEvent seen);
}
