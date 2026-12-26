import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

/// `thirdParties`: the people the owner settles with. The Ledger Writer moves their balance.
abstract interface class ThirdPartyRepository {
  /// By name.
  Stream<DocList<FinanceThirdParty>> watchThirdParties();

  /// Both balances start equal.
  void create(FinanceThirdParty thirdParty);

  /// The balance follows a corrected opening balance by the difference; nothing else here moves it.
  void update(Doc<FinanceThirdParty> before, FinanceThirdParty after);
  void delete(String id);

  /// Any transaction with this person, even a deleted one. Needs the server.
  Future<bool> isInUse(String id);
}
