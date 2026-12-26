import 'package:castros_core/store.dart';

/// Changes of transactions the server has not answered yet, kept on the phone. The SDK sends what is
/// waiting after the app is opened again, but no longer tells anyone when the server refuses it.
class UnansweredChanges {
  UnansweredChanges(this._marks);

  static const _name = 'unanswered';

  final SyncMarks _marks;

  /// Transaction of each receipt.
  Map<String, String> read() => {
    for (final line in (_marks.read(_name) ?? '').split('\n'))
      if (line.split(' ') case [final receipt, final transaction]) receipt: transaction,
  };

  void add(String receipt, String transaction) => _write(read()..[receipt] = transaction);

  void remove(String receipt) => _write(read()..remove(receipt));

  void _write(Map<String, String> changes) =>
      _marks.write(_name, [for (final MapEntry(:key, :value) in changes.entries) '$key $value'].join('\n'));
}
