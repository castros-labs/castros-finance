import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

/// Merchants and the categorisation rules (RF-FIN-11, 21…27).
abstract interface class RulesRepository {
  /// Latest used first, without the ones merged into another.
  Stream<DocList<FinanceEntity>> watchEntities();
  Stream<DocList<FinanceCategoryRule>> watchRules();

  void createRule(FinanceCategoryRule rule);

  /// Rules with fixed ids: the starter ones.
  void createRules(Map<String, FinanceCategoryRule> rules);
  void updateRule(Doc<FinanceCategoryRule> before, FinanceCategoryRule after);
}
