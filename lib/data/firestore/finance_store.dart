import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../application/doc.dart';
import '../../domain/setup/setup_rules.dart';
import 'cached_collection.dart';
import 'firestore_json.dart';

/// What the repositories share: `finance/main`, contract-checked reads, batches that do not wait
/// for the server and the audit trail.
class FinanceStore {
  FinanceStore({required this._marks});

  static const _serverTimeout = Duration(seconds: 10);

  final SyncMarks _marks;
  final _writeErrors = StreamController<String>.broadcast();

  // Never cached: signing out terminates the instance and the next session gets a new one.
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get main => _db.collection('finance').doc('main');
  CollectionReference<Map<String, dynamic>> collection(String name) => main.collection(name);

  /// Owner settings shared with the Hub.
  DocumentReference<Map<String, dynamic>> get systemSettings => _db.collection('system').doc('settings');

  /// Error codes of writes refused by the server.
  Stream<String> get writeErrors => _writeErrors.stream;

  void dispose() => unawaited(_writeErrors.close());

  Stream<DocList<T>> watch<T>(
    Query<Map<String, dynamic>> query,
    T Function(Object? json) decode,
    int Function(Doc<T> a, Doc<T> b) compare,
  ) => query.snapshots(includeMetadataChanges: true).map((snapshot) => _decode(snapshot, decode, compare));

  /// A whole reference collection. It comes from the copy on the phone, and only the changes are
  /// read from the server: opening the app does not cost more as the collection grows (RF-HUB-42).
  Stream<DocList<T>> watchCached<T>(
    CollectionReference<Map<String, dynamic>> collection,
    T Function(Object? json) decode,
    int Function(Doc<T> a, Doc<T> b) compare,
  ) => CachedCollection(
    collection,
    main: main,
    marks: _marks,
  ).snapshots.map((snapshot) => _decode(snapshot, decode, compare));

  DocList<T> _decode<T>(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    T Function(Object? json) decode,
    int Function(Doc<T> a, Doc<T> b) compare,
  ) {
    final docs = [for (final doc in snapshot.docs) ?read(doc, decode)];
    return DocList(docs..sort(compare), invalid: snapshot.docs.length - docs.length);
  }

  /// Null when the document does not exist or breaks its contract.
  Doc<T>? read<T>(DocumentSnapshot<Map<String, dynamic>> doc, T Function(Object? json) decode) {
    final data = doc.data();
    if (data == null) return null;
    try {
      return Doc(
        doc.id,
        decode(toContractJson(data)),
        pending: doc.metadata.hasPendingWrites,
        createdAt: switch (data['createdAt']) {
          final Timestamp t => t.toDate(),
          _ => null,
        },
      );
    } on ContractViolation catch (violation) {
      // The field only: values are personal data.
      debugPrint('finance: invalid document in ${doc.reference.parent.id} at ${violation.path}');
      return null;
    }
  }

  /// What only the server knows for sure. Offline it is refused with `needsConnection`.
  Future<QuerySnapshot<Map<String, dynamic>>> fromServer(Query<Map<String, dynamic>> query) async {
    try {
      return await query.get(const GetOptions(source: Source.server)).timeout(_serverTimeout);
    } on TimeoutException {
      throw const SetupException(SetupIssue.needsConnection);
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') throw const SetupException(SetupIssue.needsConnection);
      rethrow;
    }
  }

  /// True when one of the [queries] finds something.
  Future<bool> anyOnServer(List<Query<Map<String, dynamic>>> queries) async {
    final results = await Future.wait([for (final query in queries) fromServer(query.limit(1))]);
    return results.any((snapshot) => snapshot.docs.isNotEmpty);
  }

  /// The local cache changes at once; the commit itself only ends when the server answers, so
  /// nothing waits for it. A [quiet] write is not reported to the owner if the server refuses it.
  ///
  /// Every batch creates a receipt. The SDK sends a batch again when its confirmation is lost, and
  /// increments would count twice: the rules only let a receipt be created, so they refuse the copy.
  /// With fixed [receiptIds], the server accepts only one batch with each of them, ever; [onRepeated]
  /// runs when it refuses one because it already has some.
  void commit(
    void Function(WriteBatch batch) fill, {
    bool quiet = false,
    List<String>? receiptIds,
    Future<void> Function()? onRepeated,
  }) {
    final batch = _db.batch();
    fill(batch);
    final receipts = [
      for (final id in receiptIds ?? const [null]) receipt(id),
    ];
    for (final receipt in receipts) {
      batch.set(receipt, {'at': FieldValue.serverTimestamp()});
    }
    unawaited(
      batch.commit().catchError((Object error) async {
        final code = error is FirebaseException ? error.code : error.runtimeType.toString();
        if (code == 'permission-denied' && await _wasApplied(receipts)) {
          debugPrint('finance: repeated write refused');
          await onRepeated?.call();
          return;
        }
        debugPrint('finance: write refused ($code)');
        if (!quiet && !_writeErrors.isClosed) _writeErrors.add(code);
      }),
    );
  }

  /// The proof that a batch reached the server.
  DocumentReference<Map<String, dynamic>> receipt([String? id]) => collection('writes').doc(id);

  /// True when the server already has part of the refused batch.
  Future<bool> _wasApplied(List<DocumentReference<Map<String, dynamic>>> receipts) async {
    try {
      final snapshots = await Future.wait([
        for (final receipt in receipts) receipt.get(const GetOptions(source: Source.server)),
      ]).timeout(_serverTimeout);
      return snapshots.any((snapshot) => snapshot.exists);
    } on Object {
      return false; // Not known: better one warning too many.
    }
  }

  /// A change that depends on what the server has at this moment. Only with a connection; when it
  /// fails nothing changes, and the next time the app opens tries again.
  Future<void> transaction(Future<void> Function(Transaction transaction) change) async {
    try {
      await _db.runTransaction(change, timeout: _serverTimeout);
    } on FirebaseException catch (error) {
      debugPrint('finance: transaction failed (${error.code})');
    }
  }

  /// Deletes documents of reference collections and tells the other devices, which only ask for
  /// changes and would never notice.
  void deleteForGood(WriteBatch batch, Iterable<DocumentReference<Map<String, dynamic>>> documents) {
    documents.forEach(batch.delete);
    batch.set(main, {
      'schemaVersion': 1,
      'lastDeletionAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Append-only entry (RF-HUB-38). No names or amounts in the summary.
  void audit(
    WriteBatch batch,
    DocumentReference<Map<String, dynamic>> target,
    String summary, {
    String action = 'delete',
  }) => batch.set(_db.collection('audit').doc('main').collection('entries').doc(), {
    'at': FieldValue.serverTimestamp(),
    'app': 'finance',
    'action': action,
    'targetPath': target.path,
    'summary': summary,
    'schemaVersion': 1,
  });
}
