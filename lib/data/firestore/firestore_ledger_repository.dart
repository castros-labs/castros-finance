import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../application/doc.dart';
import '../../application/ledger/ledger_repository.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import 'finance_store.dart';
import 'firestore_json.dart';
import 'statement_fields.dart';

/// The Ledger Writer (docs/05-architecture.md): the only code that writes transactions, summaries,
/// statements and the balances they move.
class FirestoreLedgerRepository implements LedgerRepository {
  const FirestoreLedgerRepository(this._store);

  final FinanceStore _store;

  static const _summaryCounters = [
    'incomeCents',
    'expenseCents',
    'activityInCents',
    'activityOutCents',
    'neutralCents',
    'investedCents',
    'roundUpCents',
    'txCount',
  ];

  CollectionReference<Map<String, dynamic>> get _transactions => _store.collection('transactions');
  CollectionReference<Map<String, dynamic>> get _statements => _store.collection('cardStatements');
  CollectionReference<Map<String, dynamic>> get _entities => _store.collection('entities');

  // ---------------------------------------------------------------- reads

  @override
  Stream<DocList<FinanceTransaction>> watchMonth(YearMonth month) =>
      _watch(_transactions.where('accountingMonth', isEqualTo: '$month').orderBy('transactionDate', descending: true));

  @override
  Stream<DocList<FinanceCardStatement>> watchStatements() =>
      _store.watchCached(_statements, FinanceCardStatement.fromJson, (a, b) => a.id.compareTo(b.id));

  @override
  Stream<DocList<FinanceTransaction>> watchStatementTransactions(String statementId) =>
      _watch(_transactions.where('statementId', isEqualTo: statementId));

  @override
  Stream<DocList<FinanceTransaction>> watchStatementPayments(String statementId) =>
      _watch(_transactions.where(FieldPath(['statementPayments', statementId]), isGreaterThan: 0));

  @override
  Stream<DocList<FinanceTransaction>> watchThirdPartyTransactions(String thirdPartyId) =>
      _watch(_transactions.where('thirdParty.thirdPartyId', isEqualTo: thirdPartyId));

  @override
  Stream<DocList<FinanceTransaction>> watchPending() => _watch(
    _transactions.where('status', isEqualTo: FinanceTransactionStatus.pending.wire),
    where: (tx) => true,
    compare: (a, b) => _newestFirst(b, a),
  );

  @override
  Stream<DocList<FinanceTransaction>> watchOccurrences(String recurringId) =>
      _watch(_transactions.where('recurringId', isEqualTo: recurringId), where: (tx) => true);

  /// Only what has effects, unless [where] says otherwise.
  Stream<DocList<FinanceTransaction>> _watch(
    Query<Map<String, dynamic>> query, {
    bool Function(FinanceTransaction tx) where = _isConfirmed,
    int Function(Doc<FinanceTransaction> a, Doc<FinanceTransaction> b) compare = _newestFirst,
  }) => _store
      .watch(query, FinanceTransaction.fromJson, compare)
      .map(
        (list) =>
            DocList([...list.docs.where((tx) => !_isDeleted(tx.value) && where(tx.value))], invalid: list.invalid),
      );

  @override
  Stream<Doc<FinanceTransaction>?> watchTransaction(String id) =>
      _transactions.doc(id).snapshots(includeMetadataChanges: true).map((snapshot) {
        final tx = _store.read(snapshot, FinanceTransaction.fromJson);
        return tx == null || _isDeleted(tx.value) ? null : tx;
      });

  @override
  Stream<FinanceMonthSummary?> watchSummary(YearMonth month) => _store
      .collection('summaries')
      .doc('$month')
      .snapshots()
      .map((snapshot) => _store.read(snapshot, FinanceMonthSummary.fromJson)?.value);

  static bool _isConfirmed(FinanceTransaction tx) => tx.status == FinanceTransactionStatus.confirmed;
  static bool _isDeleted(FinanceTransaction tx) => tx.deletedAt?.value != null;

  /// Same day: the last one recorded comes first. Without a date it is still on its way to the server.
  static int _newestFirst(Doc<FinanceTransaction> a, Doc<FinanceTransaction> b) {
    final byDate = b.value.transactionDate.compareTo(a.value.transactionDate);
    if (byDate != 0) return byDate;
    return switch ((a.createdAt, b.createdAt)) {
      (null, null) => 0,
      (null, _) => -1,
      (_, null) => 1,
      (final createdA?, final createdB?) => createdB.compareTo(createdA),
    };
  }

  // ---------------------------------------------------------------- writes

  @override
  String newEntityId() => _entities.doc().id;

  @override
  String create(
    FinanceTransaction tx,
    LedgerEffects effects, {
    NewStatement? newStatement,
    FinanceEntity? newEntity,
    LearnedNif? learned,
  }) {
    final doc = _transactions.doc();
    _store.commit((batch) {
      batch.set(doc, forCreate({..._checked(tx), 'deletedAt': null}));
      _apply(batch, effects, newStatement);
      _applyEntities(batch, effects, usedId: tx.entityId, created: newEntity, learned: learned);
    });
    return doc.id;
  }

  /// Fields that move balances, or decide where a transaction counts. The Firestore rules have the
  /// same list.
  static const _versioned = {
    'type',
    'status',
    'transactionDate',
    'accountingMonth',
    'categoryId',
    'amountCents',
    'accountId',
    'toAccountId',
    'direction',
    'statementId',
    'statementPayments',
    'roundUp',
    'thirdParty',
  };

  /// The next version of [tx]. The server refuses it when another device was first, so increments
  /// calculated from an old version never get in.
  FinanceTransactionVersion _next(FinanceTransaction tx) =>
      FinanceTransactionVersion(id: _transactions.doc().id, after: tx.version?.id);

  static ({String id, String? version}) _changed(Doc<FinanceTransaction> tx) =>
      (id: tx.id, version: tx.value.version?.id);

  @override
  Doc<FinanceTransaction> update(
    Doc<FinanceTransaction> before,
    FinanceTransaction after,
    LedgerEffects effects, {
    NewStatement? newStatement,
    FinanceEntity? newEntity,
  }) {
    // deletedAt belongs to delete and restore, and the version is decided here.
    const own = {'deletedAt', 'version'};
    final json = changes(
      _checked(before.value)..removeWhere((key, _) => own.contains(key)),
      _checked(after)..removeWhere((key, _) => own.contains(key)),
    );
    final isNext = !effects.isEmpty || json.keys.any(_versioned.contains);
    final version = isNext ? _next(before.value) : before.value.version;
    final written = Doc(before.id, after.copyWith(version: version), pending: true, createdAt: before.createdAt);
    if (json.isEmpty && !isNext) return written;
    if (isNext) json['version'] = version!.toJson();
    _store.commit((batch) {
      batch.update(_transactions.doc(before.id), {...json, 'updatedAt': FieldValue.serverTimestamp()});
      _apply(batch, effects, newStatement);
      final isUsedNow = after.entityId != before.value.entityId || (_isConfirmed(after) && !_isConfirmed(before.value));
      _applyEntities(batch, effects, usedId: isUsedNow ? after.entityId : null, created: newEntity);
    }, changed: isNext ? _changed(before) : null);
    return written;
  }

  @override
  void awaitReceipt(String id) => _store.commit(
    (batch) => batch.update(_transactions.doc(id), {'receiptPending': true, 'updatedAt': FieldValue.serverTimestamp()}),
  );

  @override
  void removeReceipt(String id) => _store.commit(
    (batch) => batch.update(_transactions.doc(id), {
      'receipt': FieldValue.delete(),
      'receiptPending': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  /// Quiet: the owner asked for nothing, and the screens calculate the status themselves.
  @override
  void updateStatementStatus(Map<String, FinanceStatementStatus> statuses) => _store.commit((batch) {
    for (final MapEntry(key: id, value: status) in statuses.entries) {
      batch.update(_statements.doc(id), {
        'status': status.wire,
        if (status == FinanceStatementStatus.open) 'closedAt': FieldValue.delete(),
        if (status == FinanceStatementStatus.closed) 'closedAt': Timestamp.now(),
        'paidAt': status == FinanceStatementStatus.paid ? Timestamp.now() : FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }, quiet: true);

  @override
  void countHit(String ruleId) => _store.commit(
    (batch) => batch.update(_store.collection('categoryRules').doc(ruleId), {
      'hits': FieldValue.increment(1),
      'lastHitAt': Timestamp.now(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    quiet: true,
  );

  @override
  Doc<FinanceTransaction> delete(Doc<FinanceTransaction> tx, LedgerEffects effects) => _setDeleted(
    tx,
    effects,
    {
      // The device's clock: a server timestamp reads as null until it is confirmed, so offline the
      // transaction would stay on the list.
      'deletedAt': Timestamp.now(),
    },
    'Movimento eliminado',
    action: 'delete',
  );

  @override
  void restore(Doc<FinanceTransaction> tx, LedgerEffects effects) =>
      _setDeleted(tx, effects, {'deletedAt': null}, 'Eliminação desfeita', action: 'restore');

  Doc<FinanceTransaction> _setDeleted(
    Doc<FinanceTransaction> tx,
    LedgerEffects effects,
    Map<String, Object?> deletedAt,
    String summary, {
    required String action,
  }) {
    final version = _next(tx.value);
    final ref = _transactions.doc(tx.id);
    _store.commit((batch) {
      batch.update(ref, {...deletedAt, 'version': version.toJson(), 'updatedAt': FieldValue.serverTimestamp()});
      _apply(batch, effects);
      _applyEntities(batch, effects);
      _store.audit(batch, ref, summary, action: action);
    }, changed: _changed(tx));
    return Doc(tx.id, tx.value.copyWith(version: version), pending: true, createdAt: tx.createdAt);
  }

  static Map<String, Object?> _checked(FinanceTransaction tx) => FinanceTransaction.fromJson(tx.toJson()).toJson();

  /// One write per document, all with increments.
  void _apply(WriteBatch batch, LedgerEffects effects, [NewStatement? newStatement]) {
    final documents = <(LedgerDoc, String), Map<String, Object?>>{};
    for (final MapEntry(:key, :value) in effects.deltas.entries) {
      if (key.doc == LedgerDoc.entity) continue;
      final fields = documents.putIfAbsent((key.doc, key.id), () => {});
      final increment = FieldValue.increment(value);
      if (key.entry case final entry?) {
        (fields.putIfAbsent(key.field, () => <String, Object?>{})! as Map<String, Object?>)[entry] = increment;
      } else {
        fields[key.field] = increment;
      }
    }
    for (final MapEntry(key: (doc, id), value: fields) in documents.entries) {
      final updatedAt = {'updatedAt': FieldValue.serverTimestamp()};
      switch (doc) {
        case LedgerDoc.summary:
          // Merge + increment(0): the first transaction of a month creates a complete summary.
          batch.set(_store.collection('summaries').doc(id), {
            for (final counter in _summaryCounters) counter: FieldValue.increment(0),
            ...fields,
            'schemaVersion': 1,
            ...updatedAt,
          }, SetOptions(merge: true));
        case LedgerDoc.statement:
          final isNew = newStatement != null && newStatement.period.idFor(newStatement.accountId) == id;
          batch.set(
            _statements.doc(id),
            statementFields(fields, created: isNew ? newStatement : null),
            SetOptions(merge: true),
          );
        // These exist before a transaction can use them: a missing one refuses the whole batch.
        case LedgerDoc.account:
          batch.update(_store.collection('accounts').doc(id), {...fields, ...updatedAt});
        case LedgerDoc.portfolio:
          batch.update(_store.collection('portfolios').doc(id), {...fields, ...updatedAt});
        case LedgerDoc.thirdParty:
          batch.update(_store.collection('thirdParties').doc(id), {...fields, ...updatedAt});
        case LedgerDoc.entity: // In _applyEntities.
      }
    }
  }

  /// Statistics of the entities (RF-FIN-25). [usedId] is the entity this write starts to use, and
  /// [created] its document when it is new; [learned] is for one that exists.
  void _applyEntities(
    WriteBatch batch,
    LedgerEffects effects, {
    String? usedId,
    FinanceEntity? created,
    LearnedNif? learned,
  }) {
    final stats = <String, Map<String, FieldValue>>{?usedId: {}};
    for (final MapEntry(:key, :value) in effects.deltas.entries) {
      if (key.doc == LedgerDoc.entity) (stats[key.id] ??= {})[key.entry!] = FieldValue.increment(value);
    }
    for (final MapEntry(key: id, value: categories) in stats.entries) {
      // The device's clock, so that the recent ones are in order offline too.
      final used = {if (id == usedId) 'lastUsedAt': Timestamp.now()};
      if (id == usedId && created != null) {
        final json = FinanceEntity.fromJson(created.toJson()).toJson();
        batch.set(_entities.doc(id), forCreate({...json, 'categoryStats': categories, ...used, 'deletedAt': null}));
      } else {
        batch.update(_entities.doc(id), {
          // One path per category: a nested map would replace the other ones.
          for (final MapEntry(key: category, value: count) in categories.entries) 'categoryStats.$category': count,
          ...used,
          if (id == usedId && learned != null) ...{
            'nifs': FieldValue.arrayUnion([learned.nif]),
            'legalName': ?learned.legalName,
          },
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
  }
}
