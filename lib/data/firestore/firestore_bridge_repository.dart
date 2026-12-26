import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/store.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../application/bridge/bridge_repository.dart';
import '../../domain/bridge/bridge_rules.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import '../../domain/ledger/transaction_rules.dart';
import 'finance_store.dart';
import 'write_effects.dart';

class FirestoreBridgeRepository implements BridgeRepository {
  const FirestoreBridgeRepository(this._store);

  final FinanceStore _store;

  CollectionReference<Map<String, dynamic>> get _events =>
      _store.db.collection('bridge').doc('main').collection('events');
  CollectionReference<Map<String, dynamic>> get _transactions => _store.collection('transactions');

  @override
  Stream<DocList<BridgeEvent>> watchPending() =>
      _store.watch(_events.where('status', isEqualTo: BridgeEventStatus.pending.wire), BridgeEvent.fromJson, (a, b) {
        final byDate = a.value.occurredOn.compareTo(b.value.occurredOn);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });

  @override
  Stream<BridgeEvent?> watchEvent(String id) => _events.doc(id).snapshots().map(_event);

  BridgeEvent? _event(DocumentSnapshot<Map<String, dynamic>> snapshot) =>
      _store.read(snapshot, BridgeEvent.fromJson)?.value;

  @override
  Future<FinanceTransaction> confirm(
    BridgeEvent seen,
    String accountId, {
    required FinanceCategory category,
    required LisbonDate today,
    required bool remember,
  }) => _store.onServer((server) async {
    final document = _events.doc(seen.eventId);
    final event = _event(await server.get(document));
    // Confirmed before: on another device, or here and the answer was lost.
    if (event?.financeTransactionId case final id? when event!.status == BridgeEventStatus.confirmed) {
      final confirmed = _store.read(await server.get(_transactions.doc(id)), FinanceTransaction.fromJson)?.value;
      if (confirmed != null) return confirmed;
    }
    _checkUnanswered(event, seen);

    final original = event!.kind == BridgeEventKind.reversal ? await _original(server, event) : null;
    final fixed = BridgeRules.fixedAccountOf(event, original);
    // Moved to another account since the owner saw it.
    if (fixed != null && fixed != accountId) throw const LedgerException(LedgerIssue.bridgeChanged);

    final account = _store
        .read(await server.get(_store.collection('accounts').doc(accountId)), FinanceAccount.fromJson)
        ?.value;
    if (account == null) throw const LedgerException(LedgerIssue.accountNotFound);
    if (account.archived && fixed == null) throw const LedgerException(LedgerIssue.accountArchived);
    final issue = BridgeRules.check(event.occurredOn, account, today: today);
    if (issue != null) throw LedgerException(issue);

    final (tx, period) = BridgeRules.entryOf(event, accountId, account);
    NewStatement? newStatement;
    if (period != null) {
      final statement = await server.get(_store.collection('cardStatements').doc(tx.statementId));
      if (!statement.exists) newStatement = (accountId: accountId, period: period);
    }

    // Nothing is read after this line.
    final transaction = _transactions.doc(BridgeRules.transactionId(event.eventId));
    final json = FinanceTransaction.fromJson(tx.toJson()).toJson();
    server.set(transaction, forCreate({...json, 'deletedAt': null}));
    writeEffects(
      _store,
      LedgerEffects.of(tx, category),
      update: server.update,
      merge: (document, fields) => server.set(document, fields, SetOptions(merge: true)),
      newStatement: newStatement,
    );
    server.update(document, {
      'status': BridgeEventStatus.confirmed.wire,
      'financeTransactionId': transaction.id,
      'confirmedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (remember) {
      server.set(_store.main, {
        'schemaVersion': 1,
        'fundingKeyMap': {event.fundingKey: accountId},
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    return tx;
  });

  @override
  Future<void> dismiss(BridgeEvent seen) => _store.onServer((server) async {
    final document = _events.doc(seen.eventId);
    final event = _event(await server.get(document));
    if (event?.status == BridgeEventStatus.dismissed) return;
    _checkUnanswered(event, seen);
    server.update(document, {'status': BridgeEventStatus.dismissed.wire, 'updatedAt': FieldValue.serverTimestamp()});
  });

  static void _checkUnanswered(BridgeEvent? event, BridgeEvent seen) {
    if (event == null) throw const LedgerException(LedgerIssue.bridgeChanged);
    if (event.status != BridgeEventStatus.pending) throw const LedgerException(LedgerIssue.bridgeAnswered);
    if (!BridgeRules.isSame(event, seen)) throw const LedgerException(LedgerIssue.bridgeChanged);
  }

  Future<BridgeOriginal> _original(Transaction server, BridgeEvent reversal) async {
    final original = _event(await server.get(_events.doc(reversal.reversesEventId)));
    if (original == null) throw const LedgerException(LedgerIssue.bridgeChanged);
    final id = original.financeTransactionId;
    if (original.status != BridgeEventStatus.confirmed || id == null) return (status: original.status, accountId: null);
    final tx = _store.read(await server.get(_transactions.doc(id)), FinanceTransaction.fromJson)?.value;
    if (tx == null) throw const LedgerException(LedgerIssue.bridgeChanged);
    return (status: original.status, accountId: tx.accountId);
  }
}
