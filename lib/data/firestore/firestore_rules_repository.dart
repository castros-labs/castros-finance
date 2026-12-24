import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../application/categorization/rules_repository.dart';
import '../../application/doc.dart';
import 'finance_store.dart';
import 'firestore_json.dart';

/// `entities` (read only: the Ledger Writer creates and counts them) and `categoryRules`.
class FirestoreRulesRepository implements RulesRepository {
  const FirestoreRulesRepository(this._store);

  final FinanceStore _store;

  CollectionReference<Map<String, dynamic>> get _rules => _store.collection('categoryRules');

  @override
  Stream<DocList<FinanceEntity>> watchEntities() => _store
      .watchCached(_store.collection('entities'), FinanceEntity.fromJson, _latestFirst)
      .map((list) => DocList([...list.docs.where((e) => e.value.deletedAt?.value == null)], invalid: list.invalid));

  @override
  Stream<DocList<FinanceCategoryRule>> watchRules() =>
      _store.watchCached(_rules, FinanceCategoryRule.fromJson, _byLevel);

  static int _latestFirst(Doc<FinanceEntity> a, Doc<FinanceEntity> b) {
    final byUse = switch ((a.value.lastUsedAt, b.value.lastUsedAt)) {
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
      (final usedA?, final usedB?) => usedB.compareTo(usedA),
    };
    return byUse != 0 ? byUse : a.value.normalizedName.compareTo(b.value.normalizedName);
  }

  static int _byLevel(Doc<FinanceCategoryRule> a, Doc<FinanceCategoryRule> b) {
    final byKind = a.value.kind.index.compareTo(b.value.kind.index);
    if (byKind != 0) return byKind;
    final byPriority = a.value.priority.compareTo(b.value.priority);
    if (byPriority != 0) return byPriority;
    final byKeyword = (a.value.keyword ?? '').compareTo(b.value.keyword ?? '');
    return byKeyword != 0 ? byKeyword : a.id.compareTo(b.id);
  }

  @override
  void createRule(FinanceCategoryRule rule) => createRules({_rules.doc().id: rule});

  @override
  void createRules(Map<String, FinanceCategoryRule> rules) => _store.commit((batch) {
    for (final MapEntry(key: id, value: rule) in rules.entries) {
      batch.set(_rules.doc(id), forCreate(_checked(rule)));
    }
  });

  @override
  void updateRule(Doc<FinanceCategoryRule> before, FinanceCategoryRule after) {
    final json = changes(before.value.toJson(), _checked(after));
    if (json.isEmpty) return;
    _store.commit((batch) => batch.update(_rules.doc(before.id), {...json, 'updatedAt': FieldValue.serverTimestamp()}));
  }

  static Map<String, Object?> _checked(FinanceCategoryRule rule) =>
      FinanceCategoryRule.fromJson(rule.toJson()).toJson();
}
