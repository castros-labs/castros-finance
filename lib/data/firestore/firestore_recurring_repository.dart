import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../application/doc.dart';
import '../../application/recurring/recurring_repository.dart';
import '../../domain/recurring/recurring_rules.dart';
import 'finance_store.dart';
import 'firestore_json.dart';

/// `finance/main/recurring`.
class FirestoreRecurringRepository implements RecurringRepository {
  const FirestoreRecurringRepository(this._store);

  final FinanceStore _store;

  CollectionReference<Map<String, dynamic>> get _recurring => _store.collection('recurring');

  @override
  Stream<DocList<FinanceRecurring>> watchRecurring() =>
      _store.watchCached(_recurring, FinanceRecurring.fromJson, (a, b) {
        final byDate = a.value.nextDueDate.compareTo(b.value.nextDueDate);
        if (byDate != 0) return byDate;
        return normalizeText(a.value.template.description).compareTo(normalizeText(b.value.template.description));
      });

  @override
  void create(FinanceRecurring recurring) =>
      _store.commit((batch) => batch.set(_recurring.doc(), forCreate(_checked(recurring))));

  @override
  void update(Doc<FinanceRecurring> before, FinanceRecurring after) {
    final json = _changes(before.value, after);
    if (json.isNotEmpty) _store.commit((batch) => batch.update(_recurring.doc(before.id), json));
  }

  @override
  void delete(String id) => _store.commit((batch) {
    _store.deleteForGood(batch, [_recurring.doc(id)]);
    _store.audit(batch, _recurring.doc(id), 'Movimento recorrente apagado');
  });

  static String _occurrenceId(String recurringId, YearMonth month) => 'rec-$recurringId-$month';

  /// The same id for each transaction and its receipt. A device that was offline while another one
  /// created one of these months is refused whole, instead of making a confirmed transaction pending
  /// again.
  @override
  void createOccurrences(
    Doc<FinanceRecurring> before,
    FinanceRecurring after,
    Map<YearMonth, FinanceTransaction> occurrences,
  ) => _store.commit(
    (batch) {
      for (final MapEntry(key: month, value: transaction) in occurrences.entries) {
        final json = FinanceTransaction.fromJson(transaction.toJson()).toJson();
        final id = _occurrenceId(before.id, month);
        batch.set(_store.collection('transactions').doc(id), forCreate({...json, 'deletedAt': null}));
      }
      batch.update(_recurring.doc(before.id), _changes(before.value, after));
    },
    receiptIds: [for (final month in occurrences.keys) _occurrenceId(before.id, month)],
    onRepeated: () => _catchUp(before.id, occurrences.keys.toSet()),
    quiet: true,
  );

  /// Moves the next date past the [months] that the server already has. It only goes forward, and
  /// stops at the first month that is missing.
  Future<void> _catchUp(String id, Set<YearMonth> months) => _store.transaction((transaction) async {
    final server = _store.read(await transaction.get(_recurring.doc(id)), FinanceRecurring.fromJson);
    if (server == null) return;
    var value = server.value;
    while (value.active && months.contains(value.nextDueDate.yearMonth)) {
      final month = value.nextDueDate.yearMonth;
      final receipt = await transaction.get(_store.receipt(_occurrenceId(id, month)));
      if (!receipt.exists) break;
      value = RecurringRules.advance(value, month);
    }
    final json = _changes(server.value, value);
    if (json.isNotEmpty) transaction.update(_recurring.doc(id), json);
  });

  @override
  void rememberAmount(String id, Money amount) => _store.commit(
    (batch) => batch.update(_recurring.doc(id), {
      'template.amountCents': amount.cents,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
    quiet: true,
  );

  /// Empty when nothing changed.
  static Map<String, Object?> _changes(FinanceRecurring before, FinanceRecurring after) {
    final json = changes(before.toJson(), _checked(after));
    return json.isEmpty ? json : {...json, 'updatedAt': FieldValue.serverTimestamp()};
  }

  static Map<String, Object?> _checked(FinanceRecurring recurring) =>
      FinanceRecurring.fromJson(recurring.toJson()).toJson();
}
