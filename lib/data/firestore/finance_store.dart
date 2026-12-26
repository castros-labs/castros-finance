import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/store.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../domain/setup/setup_rules.dart';
import 'unanswered_changes.dart';

/// What the repositories share beyond [DomainStore]: batches that do not wait for the server and
/// never count twice.
class FinanceStore extends DomainStore {
  FinanceStore({required super.marks}) : super('finance');

  final _lostChanges = StreamController<String>.broadcast();
  late final _unanswered = UnansweredChanges(marks);

  /// From before the app was closed: nothing listens to their answers.
  late final Map<String, String> _inherited = _unanswered.read();

  /// Name of a transaction whose change was refused because another device changed it first.
  Stream<String> get lostChanges => _lostChanges.stream;

  @override
  void dispose() {
    unawaited(_lostChanges.close());
    super.dispose();
  }

  /// Offline it is refused with `needsConnection`.
  @override
  Future<QuerySnapshot<Map<String, dynamic>>> fromServer(Query<Map<String, dynamic>> query) async {
    try {
      return await super.fromServer(query);
    } on NeedsConnection {
      throw const SetupException(SetupIssue.needsConnection);
    }
  }

  /// The same.
  @override
  Future<T> onServer<T>(Future<T> Function(Transaction transaction) change) async {
    try {
      return await super.onServer(change);
    } on NeedsConnection {
      throw const SetupException(SetupIssue.needsConnection);
    }
  }

  /// The local cache changes at once; the commit itself only ends when the server answers, so
  /// nothing waits for it. A [quiet] write is not reported to the owner if the server refuses it.
  ///
  /// Every batch creates a receipt. The SDK sends a batch again when its confirmation is lost, and
  /// increments would count twice: the rules only let a receipt be created, so they refuse the copy.
  /// With fixed [receiptIds], the server accepts only one batch with each of them, ever; [onRepeated]
  /// runs when it refuses one because it already has some. [changed] is the transaction it changes,
  /// with the version it was made from.
  void commit(
    void Function(WriteBatch batch) fill, {
    bool quiet = false,
    List<String>? receiptIds,
    Future<void> Function()? onRepeated,
    ({String id, String? version})? changed,
  }) {
    _inherited; // Read before this change joins them.
    final batch = db.batch();
    fill(batch);
    final receipts = [
      for (final id in receiptIds ?? const [null]) receipt(id),
    ];
    for (final receipt in receipts) {
      batch.set(receipt, {'at': FieldValue.serverTimestamp()});
    }
    if (changed != null) _unanswered.add(receipts.first.id, changed.id);
    unawaited(
      batch
          .commit()
          .catchError((Object error) async {
            final code = error is FirebaseException ? error.code : error.runtimeType.toString();
            if (code == 'permission-denied' && await _wasApplied(receipts)) {
              debugPrint('finance: repeated write refused');
              await onRepeated?.call();
              return;
            }
            debugPrint('finance: write refused ($code)');
            if (changed != null && code == 'permission-denied') {
              if (await _reportLost(changed.id, from: changed.version)) return;
            }
            if (!quiet) addWriteError(code);
          })
          .whenComplete(() {
            if (changed != null) _unanswered.remove(receipts.first.id);
          }),
    );
  }

  /// Tells the owner about a refused change, once for each version that won. False when the version
  /// on the server is still [from]: something else refused it.
  Future<bool> _reportLost(String id, {required String? from}) async {
    try {
      final snapshot = await collection('transactions')
          .doc(id)
          .get(const GetOptions(source: Source.server))
          .timeout(DomainStore.serverTimeout);
      final tx = read(snapshot, FinanceTransaction.fromJson)?.value;
      if (tx == null || tx.version?.id == from) return false;
      if (_reported.add('$id ${tx.version?.id}') && !_lostChanges.isClosed) {
        _lostChanges.add(tx.entityName ?? tx.description);
      }
      return true;
    } on Object {
      return false;
    }
  }

  final _reported = <String>{};

  /// What was still waiting when the app was closed: waits until it is sent, and tells what was
  /// refused. A change that got in left its receipt on the server.
  Future<void> checkInherited() async {
    if (_inherited.isEmpty) return;
    final changes = {..._inherited};
    _inherited.clear();
    try {
      await db.waitForPendingWrites();
      for (final MapEntry(key: id, value: transaction) in changes.entries) {
        final snapshot = await receipt(id)
            .get(const GetOptions(source: Source.server))
            .timeout(DomainStore.serverTimeout);
        if (!snapshot.exists) await _reportLost(transaction, from: '');
        _unanswered.remove(id);
      }
    } on Object catch (error) {
      // Not known yet: the next start asks again.
      debugPrint('finance: could not check earlier changes (${error.runtimeType})');
    }
  }

  /// The proof that a batch reached the server.
  DocumentReference<Map<String, dynamic>> receipt([String? id]) => collection('writes').doc(id);

  /// True when the server already has part of the refused batch.
  Future<bool> _wasApplied(List<DocumentReference<Map<String, dynamic>>> receipts) async {
    try {
      final snapshots = await Future.wait([
        for (final receipt in receipts) receipt.get(const GetOptions(source: Source.server)),
      ]).timeout(DomainStore.serverTimeout);
      return snapshots.any((snapshot) => snapshot.exists);
    } on Object {
      return false; // Not known: better one warning too many.
    }
  }

  /// A change that depends on what the server has at this moment. Only with a connection; when it
  /// fails nothing changes, and the next time the app opens tries again.
  Future<void> transaction(Future<void> Function(Transaction transaction) change) async {
    try {
      await db.runTransaction(change, timeout: DomainStore.serverTimeout);
    } on FirebaseException catch (error) {
      debugPrint('finance: transaction failed (${error.code})');
    }
  }
}
