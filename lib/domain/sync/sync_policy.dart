import 'dart:convert';

/// A server timestamp with its full precision.
typedef ServerTime = ({int seconds, int nanoseconds});

/// Up to where the local copy of a collection follows the server. No names or amounts.
final class SyncMark {
  const SyncMark({required this.updatedAt, required this.documents, required this.deletion, required this.fullAt});

  /// Newest `updatedAt` the server confirmed; null while the collection is empty.
  final ServerTime? updatedAt;

  /// How many documents the local copy had.
  final int documents;

  /// `finance/main.lastDeletionAt` of the last full read.
  final ServerTime? deletion;

  /// Device time of the last full read.
  final DateTime fullAt;

  SyncMark copyWith({ServerTime? updatedAt, int? documents}) => SyncMark(
    updatedAt: updatedAt ?? this.updatedAt,
    documents: documents ?? this.documents,
    deletion: deletion,
    fullAt: fullAt,
  );

  String encode() => jsonEncode([
    1,
    updatedAt?.seconds,
    updatedAt?.nanoseconds,
    documents,
    deletion?.seconds,
    deletion?.nanoseconds,
    fullAt.millisecondsSinceEpoch,
  ]);

  /// Null for anything that this version did not write: the collection is then read in full.
  static SyncMark? tryDecode(String? text) {
    if (text == null) return null;
    try {
      if (jsonDecode(text) case [
        1,
        final int? seconds,
        final int? nanoseconds,
        final int documents,
        final int? deletionSeconds,
        final int? deletionNanoseconds,
        final int fullAt,
      ]) {
        return SyncMark(
          updatedAt: _time(seconds, nanoseconds),
          documents: documents,
          deletion: _time(deletionSeconds, deletionNanoseconds),
          fullAt: DateTime.fromMillisecondsSinceEpoch(fullAt),
        );
      }
    } on FormatException {
      // Below.
    }
    return null;
  }

  static ServerTime? _time(int? seconds, int? nanoseconds) =>
      seconds == null || nanoseconds == null ? null : (seconds: seconds, nanoseconds: nanoseconds);
}

/// What a collection with a local copy has to ask the server (RF-HUB-42).
abstract final class SyncPolicy {
  /// A safety net for writes that forgot `updatedAt` or `lastDeletionAt`.
  static const maxAge = Duration(days: 30);

  /// True when only the documents changed after [mark] are needed; false for the whole collection.
  static bool canReadChanges(
    SyncMark? mark, {
    required int cached,
    required ServerTime? deletion,
    required DateTime now,
  }) {
    if (mark == null || mark.updatedAt == null) return false;
    if (cached < mark.documents) return false; // Part of the local copy is gone.
    if (deletion != mark.deletion) return false; // Deleted documents never show up as changes.
    final age = now.difference(mark.fullAt);
    return !age.isNegative && age < maxAge;
  }

  /// True when what is on the phone can be shown before the server answers. An empty copy cannot:
  /// it would look like a new account.
  static bool canShow(SyncMark? mark, {required int cached}) => cached > 0 || mark?.documents == 0;

  static ServerTime? newest(ServerTime? a, ServerTime? b) {
    if (a == null || b == null) return a ?? b;
    final bySeconds = a.seconds.compareTo(b.seconds);
    return (bySeconds != 0 ? bySeconds : a.nanoseconds.compareTo(b.nanoseconds)) >= 0 ? a : b;
  }
}
