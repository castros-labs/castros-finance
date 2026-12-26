import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import 'finance_store.dart';
import 'statement_fields.dart';

typedef WriteFields = void Function(DocumentReference<Map<String, dynamic>> document, Map<String, Object?> fields);

const _summaryCounters = [
  'incomeCents',
  'expenseCents',
  'activityInCents',
  'activityOutCents',
  'neutralCents',
  'investedCents',
  'roundUpCents',
  'txCount',
];

/// The only code that moves balances, summaries and statements: one write per document, all with
/// increments. [update] and [merge] belong to a batch or to a transaction on the server.
void writeEffects(
  FinanceStore store,
  LedgerEffects effects, {
  required WriteFields update,
  required WriteFields merge,
  NewStatement? newStatement,
}) {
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
        merge(store.collection('summaries').doc(id), {
          for (final counter in _summaryCounters) counter: FieldValue.increment(0),
          ...fields,
          'schemaVersion': 1,
          ...updatedAt,
        });
      case LedgerDoc.statement:
        final isNew = newStatement != null && newStatement.period.idFor(newStatement.accountId) == id;
        merge(
          store.collection('cardStatements').doc(id),
          statementFields(fields, created: isNew ? newStatement : null),
        );
      // These exist before a transaction can use them: a missing one refuses the whole change.
      case LedgerDoc.account:
        update(store.collection('accounts').doc(id), {...fields, ...updatedAt});
      case LedgerDoc.portfolio:
        update(store.collection('portfolios').doc(id), {...fields, ...updatedAt});
      case LedgerDoc.thirdParty:
        update(store.collection('thirdParties').doc(id), {...fields, ...updatedAt});
      case LedgerDoc.entity: // Written by the Ledger Writer, with the entity itself.
    }
  }
}
