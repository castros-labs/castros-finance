import 'package:castros_contracts/castros_contracts.dart';

import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';
import '../doc.dart';

/// Transactions, monthly summaries and card statements. Every write is one atomic batch: the
/// transaction and its effects, all with increments, so it also works offline (RF-FIN-10).
abstract interface class LedgerRepository {
  /// Transactions that count in [month], newest first, without the deleted ones.
  Stream<DocList<FinanceTransaction>> watchMonth(YearMonth month);

  /// Null when it does not exist (or was deleted).
  Stream<Doc<FinanceTransaction>?> watchTransaction(String id);

  /// Null while nothing was recorded in [month].
  Stream<FinanceMonthSummary?> watchSummary(YearMonth month);

  /// Id for an entity that is created together with its first transaction.
  String newEntityId();

  /// Returns the id of the transaction. [statement] describes the statement of a card transaction, to
  /// create it on first use; [newEntity] is the document of `tx.entityId` when it does not exist yet.
  String create(FinanceTransaction tx, LedgerEffects effects, {CardStatement? statement, FinanceEntity? newEntity});

  /// [effects] is `-old + new`.
  void update(
    Doc<FinanceTransaction> before,
    FinanceTransaction after,
    LedgerEffects effects, {
    CardStatement? statement,
    FinanceEntity? newEntity,
  });

  /// Statistic of a rule that decided a category. Apart from the transaction, so a rule that was
  /// deleted on another device never refuses it.
  void countHit(String ruleId);

  /// Soft delete, audited (RF-FIN-20).
  void delete(String id, LedgerEffects effects);
  void restore(String id, LedgerEffects effects);
}
