import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../domain/sync/sync_policy.dart';

/// Where the [SyncMark] of each collection is kept on this phone.
typedef SyncMarks = ({String? Function(String name) read, void Function(String name, String mark) write});

/// Follows a whole collection from the copy on the phone and asks the server only for what changed
/// since the last time (docs/05-architecture.md). What the server sends goes into the same copy,
/// so there is one listener for the screen and another one to keep the copy up to date.
///
/// It relies on every write setting `updatedAt` and on every physical delete setting
/// `finance/main.lastDeletionAt`.
class CachedCollection {
  CachedCollection(this._collection, {required this._main, required this._marks});

  final CollectionReference<Map<String, dynamic>> _collection;
  final DocumentReference<Map<String, dynamic>> _main;
  final SyncMarks _marks;

  late final _controller = StreamController<QuerySnapshot<Map<String, dynamic>>>(onListen: _start, onCancel: _stop);
  StreamSubscription<void>? _localSubscription;
  StreamSubscription<void>? _mainSubscription;
  StreamSubscription<void>? _serverSubscription;

  SyncMark? _mark;
  QuerySnapshot<Map<String, dynamic>>? _local;

  /// The deletion marker the server confirmed; the record tells "none" from "not known yet".
  ({ServerTime? at})? _deletion;
  ({ServerTime? at})? _asked;

  /// Part of the copy is gone, so its size says nothing until the next full read.
  bool _isPartial = false;

  bool _isFirstAnswer = true;

  /// The server confirmed that the collection is empty.
  bool _isEmpty = false;

  Stream<QuerySnapshot<Map<String, dynamic>>> get snapshots => _controller.stream;

  void _start() {
    _mark = SyncMark.tryDecode(_marks.read(_collection.id));
    _localSubscription = _collection
        .snapshots(includeMetadataChanges: true, source: ListenSource.cache)
        .listen(_onLocal, onError: _controller.addError);
    _mainSubscription = _main.snapshots(includeMetadataChanges: true).listen(_onMain, onError: _controller.addError);
  }

  Future<void> _stop() async {
    await Future.wait([?_localSubscription?.cancel(), ?_mainSubscription?.cancel(), ?_serverSubscription?.cancel()]);
  }

  void _onLocal(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final isFirst = _local == null;
    _local = snapshot;
    if (isFirst) {
      _isPartial = snapshot.size < (_mark?.documents ?? 0);
    } else if (!_isPartial) {
      _remember(documents: snapshot.size); // Fewer than before is a delete.
    }
    _show();
    if (isFirst) _ask();
  }

  void _onMain(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) return;
    _deletion = (at: _time(snapshot.data()?['lastDeletionAt']));
    _ask();
  }

  /// Opens the server listener, and opens it again for everything when something was deleted.
  void _ask() {
    final (local, deletion) = (_local, _deletion);
    if (local == null || deletion == null || deletion == _asked) return;
    final mark = _mark;
    final onlyChanges =
        _asked == null &&
        SyncPolicy.canReadChanges(mark, cached: local.size, deletion: deletion.at, now: DateTime.now());
    _asked = deletion;
    _isFirstAnswer = true;

    final after = onlyChanges ? mark!.updatedAt! : null;
    final query = after == null
        ? _collection
        : _collection.where('updatedAt', isGreaterThan: Timestamp(after.seconds, after.nanoseconds));
    final previous = _serverSubscription;
    _serverSubscription = query
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) => _onServer(snapshot, isFull: after == null, deletion: deletion.at),
          onError: _controller.addError,
        );
    unawaited(previous?.cancel());
  }

  void _onServer(QuerySnapshot<Map<String, dynamic>> snapshot, {required bool isFull, required ServerTime? deletion}) {
    // The mark only moves when the server says that nothing is missing.
    if (snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites) return;
    ServerTime? newest;
    for (final doc in snapshot.docs) {
      newest = SyncPolicy.newest(newest, _time(doc.data()['updatedAt']));
    }
    // Debug builds only: how many documents each opening reads (RF-HUB-42).
    if (kDebugMode && _isFirstAnswer) {
      debugPrint('finance: sync ${_collection.id} ${isFull ? 'full' : 'changes'} ${snapshot.size}');
    }
    _isFirstAnswer = false;
    if (isFull) {
      _isEmpty = snapshot.size == 0;
      _isPartial = false;
      _mark = SyncMark(updatedAt: newest, documents: snapshot.size, deletion: deletion, fullAt: DateTime.now());
      _marks.write(_collection.id, _mark!.encode());
      _show();
    } else {
      _remember(updatedAt: SyncPolicy.newest(newest, _mark?.updatedAt));
    }
  }

  void _remember({ServerTime? updatedAt, int? documents}) {
    final before = _mark;
    if (before == null) return;
    final after = before.copyWith(updatedAt: updatedAt, documents: documents);
    if (after.updatedAt == before.updatedAt && after.documents == before.documents) return;
    _mark = after;
    _marks.write(_collection.id, after.encode());
  }

  void _show() {
    final local = _local;
    if (local == null || _controller.isClosed) return;
    if (_isEmpty || SyncPolicy.canShow(_mark, cached: local.size)) _controller.add(local);
  }

  static ServerTime? _time(Object? value) =>
      value is Timestamp ? (seconds: value.seconds, nanoseconds: value.nanoseconds) : null;
}
