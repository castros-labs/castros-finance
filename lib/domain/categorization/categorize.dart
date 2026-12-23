import 'package:castros_contracts/castros_contracts.dart';

import '../ledger/transaction_rules.dart';

/// Category of a transaction and where it came from. [ruleId] is the rule that decided it.
typedef Categorization = ({String? categoryId, FinanceCategorySource source, String? ruleId});

const uncategorized = (categoryId: null, source: FinanceCategorySource.uncategorized, ruleId: null);

/// The categorisation engine (docs/04-domain/categorization.md; finance-categorization.json).
///
/// [categoryKinds] holds the active categories only. [entityStats] is how many transactions the
/// entity has in each category.
Categorization categorize({
  required FinanceTransactionType type,
  required String description,
  required Map<String, FinanceCategoryRule> rules,
  required Map<String, FinanceCategoryKind> categoryKinds,
  String? entityId,
  Map<String, int> entityStats = const {},
  bool toCreditCard = false,
}) {
  if (_systemCategory(type, toCreditCard) case final id?) {
    return (categoryId: id, source: FinanceCategorySource.manual, ruleId: null);
  }

  bool suits(String categoryId) {
    final kind = categoryKinds[categoryId];
    return kind != null && TransactionRules.allowsCategory(type, kind);
  }

  final text = normalizeText(description);
  final usable = [
    for (final MapEntry(key: id, value: rule) in rules.entries)
      if (rule.enabled && (rule.transactionType ?? type) == type && suits(rule.categoryId)) (id: id, rule: rule),
  ];
  for (final kind in FinanceRuleKind.values) {
    final matches = [
      for (final candidate in usable)
        if (candidate.rule.kind == kind && _matches(candidate.rule, entityId, text)) candidate,
    ];
    if (matches.isEmpty) continue;
    final best = matches.reduce((a, b) => _compare(a, b) <= 0 ? a : b);
    return (
      categoryId: best.rule.categoryId,
      source: kind == FinanceRuleKind.entityType
          ? FinanceCategorySource.ruleEntity
          : FinanceCategorySource.ruleCompound,
      ruleId: best.id,
    );
  }

  final uses = [
    for (final MapEntry(key: id, value: count) in entityStats.entries)
      if (count > 0 && suits(id)) (id: id, count: count),
  ]..sort((a, b) => a.count == b.count ? a.id.compareTo(b.id) : b.count - a.count);
  final total = uses.fold(0, (sum, use) => sum + use.count);
  if (uses.firstOrNull case final top? when top.count >= 2 && top.count * 2 >= total) {
    return (categoryId: top.id, source: FinanceCategorySource.history, ruleId: null);
  }
  return uncategorized;
}

/// What the form suggests. With no description yet, the rules and the history of the entity decide;
/// only if they say nothing, its name is read as if it were the description ("Farmácia A").
Categorization suggestCategory({
  required FinanceTransactionType type,
  required String description,
  required String entityName,
  required Map<String, FinanceCategoryRule> rules,
  required Map<String, FinanceCategoryKind> categoryKinds,
  String? entityId,
  Map<String, int> entityStats = const {},
}) {
  Categorization run(String text) => categorize(
    type: type,
    description: text,
    rules: rules,
    categoryKinds: categoryKinds,
    entityId: entityId,
    entityStats: entityStats,
  );
  final typed = run(description);
  return typed.categoryId == null && description.trim().isEmpty ? run(entityName) : typed;
}

/// A keyword is a prefix that starts a word.
bool keywordMatches(String keyword, String description) =>
    _startsWord(normalizeText(keyword), normalizeText(description));

/// First word of the description that says something the name of the entity does not; empty if none.
String suggestKeyword(String description, String entityName) {
  final known = _words(entityName).toSet();
  return _words(description)
      .firstWhere((word) => _letter.allMatches(word).length >= 3 && !known.contains(word), orElse: () => '');
}

final _letter = RegExp('[a-z]');
final _separator = RegExp('[^a-z0-9]+');

Iterable<String> _words(String text) => normalizeText(text).split(_separator).where((word) => word.isNotEmpty);

String? _systemCategory(FinanceTransactionType type, bool toCreditCard) => switch (type) {
  FinanceTransactionType.transfer =>
    toCreditCard ? TransactionRules.cardPaymentCategory : TransactionRules.transferCategory,
  FinanceTransactionType.investment => 'investment',
  FinanceTransactionType.settlement => 'thirdPartySettlement',
  _ => null,
};

/// [text] is already normalised.
bool _matches(FinanceCategoryRule rule, String? entityId, String text) => switch (rule.kind) {
  FinanceRuleKind.entityKeyword => rule.entityId == entityId && _startsWord(normalizeText(rule.keyword!), text),
  FinanceRuleKind.globalKeyword => _startsWord(normalizeText(rule.keyword!), text),
  FinanceRuleKind.entityType => rule.entityId == entityId,
};

bool _startsWord(String keyword, String text) =>
    keyword.isNotEmpty && RegExp('(?:^|[^a-z0-9])${RegExp.escape(keyword)}').hasMatch(text);

int _compare(({String id, FinanceCategoryRule rule}) a, ({String id, FinanceCategoryRule rule}) b) {
  final byPriority = a.rule.priority.compareTo(b.rule.priority);
  if (byPriority != 0) return byPriority;
  final byLength = (b.rule.keyword?.length ?? 0).compareTo(a.rule.keyword?.length ?? 0);
  return byLength != 0 ? byLength : a.id.compareTo(b.id);
}
