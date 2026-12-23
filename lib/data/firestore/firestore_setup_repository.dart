import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../application/doc.dart';
import '../../application/setup/setup_repository.dart';
import '../../domain/setup/setup_rules.dart';
import 'finance_store.dart';
import 'firestore_json.dart';
import 'statement_fields.dart';

/// `finance/main` and its setup collections (castros-hub docs/03-data/firestore-schema.md).
class FirestoreSetupRepository implements SetupRepository {
  const FirestoreSetupRepository(this._store);

  static const _serverTimeout = Duration(seconds: 10);

  final FinanceStore _store;

  DocumentReference<Map<String, dynamic>> get _main => _store.main;
  CollectionReference<Map<String, dynamic>> get _accounts => _store.collection('accounts');
  CollectionReference<Map<String, dynamic>> get _methods => _store.collection('paymentMethods');
  CollectionReference<Map<String, dynamic>> get _categories => _store.collection('categories');
  CollectionReference<Map<String, dynamic>> get _portfolios => _store.collection('portfolios');
  CollectionReference<Map<String, dynamic>> get _statements => _store.collection('cardStatements');
  CollectionReference<Map<String, dynamic>> get _transactions => _store.collection('transactions');

  // ---------------------------------------------------------------- reads

  @override
  Stream<Doc<FinanceSettings>> watchSettings() => _main.snapshots(includeMetadataChanges: true).map((snapshot) {
    final data = snapshot.data();
    return Doc(
      _main.id,
      // The anchor document may not exist yet: a first run has default settings.
      data == null ? const FinanceSettings(schemaVersion: 1) : FinanceSettings.fromJson(_withVersion(data)),
      pending: snapshot.metadata.hasPendingWrites,
    );
  });

  @override
  Stream<DocList<FinanceAccount>> watchAccounts() =>
      _watch(_accounts, FinanceAccount.fromJson, (a) => (a.order, a.name));

  @override
  Stream<DocList<FinancePaymentMethod>> watchMethods() =>
      _watch(_methods, FinancePaymentMethod.fromJson, (m) => (m.order, m.name));

  @override
  Stream<DocList<FinanceCategory>> watchCategories() =>
      _watch(_categories, FinanceCategory.fromJson, (c) => (c.order, c.name));

  /// Whole collection, sorted here: they are small and stay in memory.
  Stream<DocList<T>> _watch<T>(
    CollectionReference<Map<String, dynamic>> collection,
    T Function(Object? json) decode,
    (int, String) Function(T value) sortKey,
  ) => _store.watch(collection, decode, (a, b) {
    final (orderA, nameA) = sortKey(a.value);
    final (orderB, nameB) = sortKey(b.value);
    return orderA != orderB ? orderA.compareTo(orderB) : nameA.compareTo(nameB);
  });

  /// Another client may have created `finance/main` with a merge, without the version.
  static Map<String, Object?> _withVersion(Map<String, Object?> data) => {'schemaVersion': 1, ...toContractJson(data)};

  // ---------------------------------------------------------------- writes

  @override
  String newAccountId() => _accounts.doc().id;

  @override
  String newMethodId() => _methods.doc().id;

  @override
  String newCategoryId() => _categories.doc().id;

  @override
  void createAccount(String id, FinanceAccount account, {OpeningDebt? opening}) {
    final json = FinanceAccount.fromJson(account.toJson()).toJson();
    _store.commit((batch) {
      batch.set(_accounts.doc(id), forCreate(json));
      _addOpeningDebt(batch, opening);
    });
  }

  @override
  void updateAccount(Doc<FinanceAccount> before, FinanceAccount after, {OpeningDebt? opening}) {
    // The balance belongs to the increments: it only follows a corrected opening balance.
    final json = changes(
      before.value.toJson(),
      FinanceAccount.fromJson(after.copyWith(balanceCents: before.value.balanceCents).toJson()).toJson(),
    );
    final difference = after.openingBalanceCents - before.value.openingBalanceCents;
    if (!difference.isZero) json['balanceCents'] = FieldValue.increment(difference.cents);
    if (json.isEmpty) return;
    _store.commit((batch) {
      batch.update(_accounts.doc(before.id), {...json, 'updatedAt': FieldValue.serverTimestamp()});
      _addOpeningDebt(batch, opening);
    });
  }

  void _addOpeningDebt(WriteBatch batch, OpeningDebt? opening) {
    if (opening == null) return;
    final created = opening.newStatement;
    for (final MapEntry(key: id, value: cents) in opening.totals.entries) {
      batch.set(
        _statements.doc(id),
        statementFields({
          'totalCents': FieldValue.increment(cents.cents),
        }, created: created != null && created.period.idFor(created.accountId) == id ? created : null),
        SetOptions(merge: true),
      );
    }
  }

  @override
  void deleteAccount(String id, {Iterable<String> statements = const []}) => _store.commit((batch) {
    batch
      ..delete(_accounts.doc(id))
      // Nothing uses the account, so its Round Up portfolio never received a contribution.
      ..delete(_portfolios.doc(SetupRules.roundUpPortfolioId(id)));
    for (final statement in statements) {
      batch.delete(_statements.doc(statement));
    }
    _store.audit(batch, _accounts.doc(id), 'Conta sem utilização apagada');
  });

  @override
  void saveMethod(
    String id,
    FinancePaymentMethod method, {
    FinancePaymentMethod? before,
    (String, FinancePortfolio)? roundUpPortfolio,
  }) {
    final json = FinancePaymentMethod.fromJson(method.toJson()).toJson();
    final changed = before == null ? json : changes(before.toJson(), json);
    if (changed.isEmpty) return;
    _store.commit((batch) {
      if (before == null) {
        batch.set(_methods.doc(id), forCreate(json));
      } else {
        batch.update(_methods.doc(id), {...changed, 'updatedAt': FieldValue.serverTimestamp()});
      }
      if (roundUpPortfolio case (final portfolioId, final portfolio)) {
        // Merge + increment(0): creates the portfolio, or leaves an existing total as it is.
        batch.set(_portfolios.doc(portfolioId), {
          ...FinancePortfolio.fromJson(portfolio.toJson()).toJson(),
          'contributedCents': FieldValue.increment(0),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    });
  }

  @override
  void deleteMethod(String id) => _store.commit((batch) {
    batch.delete(_methods.doc(id));
    _store.audit(batch, _methods.doc(id), 'Método de pagamento sem utilização apagado');
  });

  @override
  void setDefaultMethod(String? id) => _mergeSettings({'defaultPaymentMethodId': id ?? FieldValue.delete()});

  // The device clock on purpose: a server timestamp reads as null until it syncs, and the wizard
  // would come back while offline.
  @override
  void completeOnboarding() => _mergeSettings({'onboardingCompletedAt': Timestamp.now()});

  @override
  void createCategories(Map<String, FinanceCategory> categories) => _store.commit((batch) {
    for (final MapEntry(key: id, value: category) in categories.entries) {
      batch.set(_categories.doc(id), forCreate(FinanceCategory.fromJson(category.toJson()).toJson()));
    }
  });

  @override
  void updateCategory(Doc<FinanceCategory> before, FinanceCategory after) => _update(
    _categories.doc(before.id),
    changes(before.value.toJson(), FinanceCategory.fromJson(after.toJson()).toJson()),
  );

  @override
  void reorderAccounts(List<String> ids) => _reorder(_accounts, ids);

  @override
  void reorderMethods(List<String> ids) => _reorder(_methods, ids);

  @override
  void reorderCategories(List<String> ids) => _reorder(_categories, ids);

  void _reorder(CollectionReference<Map<String, dynamic>> collection, List<String> ids) => _store.commit((batch) {
    for (final (index, id) in ids.indexed) {
      batch.update(collection.doc(id), {'order': (index + 1) * 10, 'updatedAt': FieldValue.serverTimestamp()});
    }
  });

  void _mergeSettings(Map<String, Object?> fields) => _store.commit(
    (batch) => batch.set(_main, {
      'schemaVersion': 1,
      ...fields,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)),
  );

  void _update(DocumentReference<Map<String, dynamic>> doc, Map<String, Object?> json) {
    if (json.isEmpty) return;
    _store.commit((batch) => batch.update(doc, {...json, 'updatedAt': FieldValue.serverTimestamp()}));
  }

  // ---------------------------------------------------------------- server checks

  @override
  Future<bool> isAccountInUse(String id) => _any([
    _transactions.where('accountId', isEqualTo: id),
    _transactions.where('toAccountId', isEqualTo: id),
    _methods.where('accountId', isEqualTo: id),
    _accounts.where('creditCard.paymentAccountId', isEqualTo: id),
  ]);

  @override
  Future<bool> hasTransactionsBefore(String accountId, LisbonDate date) async {
    // Deleted transactions do not count, but they are only told apart here. If a whole page is
    // deleted, the answer is the safe one.
    const page = 20;
    // Future.wait and not a record's `.wait`: it passes on the SetupException as it is.
    final [from, to] = await Future.wait([
      _fromServer(
        _transactions
            .where('accountId', isEqualTo: accountId)
            .where('transactionDate', isLessThan: '$date')
            .orderBy('transactionDate', descending: true)
            .limit(page),
      ),
      _fromServer(_transactions.where('toAccountId', isEqualTo: accountId)),
    ]);
    bool active(QueryDocumentSnapshot<Map<String, dynamic>> doc) => doc.data()['deletedAt'] == null;
    return from.size == page ||
        from.docs.any(active) ||
        to.docs.any((doc) => active(doc) && (doc.data()['transactionDate'] as String).compareTo('$date') < 0);
  }

  @override
  Future<bool> isMethodInUse(String id) => _any([_transactions.where('paymentMethodId', isEqualTo: id)]);

  @override
  Future<Set<String>> categoryIdsOnServer() async {
    final snapshot = await _fromServer(_categories);
    return {for (final doc in snapshot.docs) doc.id};
  }

  Future<bool> _any(List<Query<Map<String, dynamic>>> queries) async {
    final results = await Future.wait([for (final query in queries) _fromServer(query.limit(1))]);
    return results.any((snapshot) => snapshot.docs.isNotEmpty);
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _fromServer(Query<Map<String, dynamic>> query) async {
    try {
      return await query.get(const GetOptions(source: Source.server)).timeout(_serverTimeout);
    } on TimeoutException {
      throw const SetupException(SetupIssue.needsConnection);
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') throw const SetupException(SetupIssue.needsConnection);
      rethrow;
    }
  }
}
