import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import 'rules_repository.dart';

/// Use cases of the categorisation rules (RF-FIN-24, 27).
final class RulesActions {
  const RulesActions(this._repository);

  final RulesRepository _repository;

  /// Same order as the levels of the engine; the Hub changes them (RF-FIN-26).
  static const _priorities = {
    FinanceRuleKind.entityKeyword: 10,
    FinanceRuleKind.globalKeyword: 20,
    FinanceRuleKind.entityType: 50,
  };

  /// "Sempre para {comerciante}".
  void learnEntity(
    DocList<FinanceCategoryRule> rules,
    String entityId,
    FinanceTransactionType type,
    String categoryId,
  ) => _learn(
    rules,
    type,
    FinanceCategoryRule(
      kind: FinanceRuleKind.entityType,
      entityId: entityId,
      transactionType: type,
      categoryId: categoryId,
      priority: _priorities[FinanceRuleKind.entityType]!,
      enabled: true,
      source: FinanceRuleSource.learned,
      schemaVersion: 1,
    ),
  );

  /// "Quando a descrição tiver…": for this entity, or for any without one. No type filter: the
  /// category already says which types it suits.
  void learnKeyword(
    DocList<FinanceCategoryRule> rules,
    String keyword,
    FinanceTransactionType type,
    String categoryId, {
    String? entityId,
  }) {
    final kind = entityId == null ? FinanceRuleKind.globalKeyword : FinanceRuleKind.entityKeyword;
    _learn(
      rules,
      type,
      FinanceCategoryRule(
        kind: kind,
        entityId: entityId,
        keyword: normalizeText(keyword),
        categoryId: categoryId,
        priority: _priorities[kind]!,
        enabled: true,
        source: FinanceRuleSource.learned,
        schemaVersion: 1,
      ),
    );
  }

  /// The same question asked twice changes the rule there is.
  void _learn(DocList<FinanceCategoryRule> rules, FinanceTransactionType type, FinanceCategoryRule wanted) {
    final same = rules.docs.where((rule) {
      final value = rule.value;
      return value.kind == wanted.kind &&
          value.entityId == wanted.entityId &&
          value.keyword == wanted.keyword &&
          (value.transactionType ?? type) == type;
    }).firstOrNull;
    if (same == null) {
      _repository.createRule(wanted);
    } else {
      _repository.updateRule(same, same.value.copyWith(categoryId: wanted.categoryId, enabled: true));
    }
  }

  void setEnabled(Doc<FinanceCategoryRule> rule, bool enabled) =>
      _repository.updateRule(rule, rule.value.copyWith(enabled: enabled));

  /// Only the ones that do not exist yet, so a rule the owner changed stays as it is.
  void addStarters(DocList<FinanceCategoryRule> rules, Iterable<String> ids) {
    final missing = {
      for (final id in ids)
        if (rules.find(id) == null) id: financeCategoryRulesSeed[id]!,
    };
    if (missing.isNotEmpty) _repository.createRules(missing);
  }
}
