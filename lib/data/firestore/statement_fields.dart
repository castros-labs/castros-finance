import 'package:castros_contracts/castros_contracts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/ledger/accounting_month.dart';

/// Merge fields that add to a card statement. One that is [created] gets its period and both totals.
Map<String, Object?> statementFields(Map<String, Object?> increments, {NewStatement? created}) => {
  if (created case (:final accountId, :final period)) ...{
    'accountId': accountId,
    'accountingMonth': '${period.accountingMonth}',
    'periodStart': '${period.start}',
    'periodEnd': '${period.end}',
    'totalCents': FieldValue.increment(0),
    'paidCents': FieldValue.increment(0),
    'status': FinanceStatementStatus.open.wire,
    'schemaVersion': 1,
  },
  ...increments,
  'updatedAt': FieldValue.serverTimestamp(),
};
