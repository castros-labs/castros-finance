import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/effects.dart';

/// An issuer NIF that an entity gets, and the name printed with it when the entity has none.
typedef LearnedNif = ({String nif, String? legalName});

/// Transactions, monthly summaries and card statements. Every write is one atomic batch: the
/// transaction and its effects, all with increments, so it also works offline (RF-FIN-10).
abstract interface class LedgerRepository {
  /// Transactions that count in [month], newest first: without the deleted, pending or skipped ones.
  Stream<DocList<FinanceTransaction>> watchMonth(YearMonth month);

  /// Null when it does not exist (or was deleted).
  Stream<Doc<FinanceTransaction>?> watchTransaction(String id);

  /// Every card statement: 12 a year per card, and a payment needs all those with debt.
  Stream<DocList<FinanceCardStatement>> watchStatements();

  /// Purchases and credits of a statement, newest first.
  Stream<DocList<FinanceTransaction>> watchStatementTransactions(String statementId);

  /// Payments that went, in full or in part, to a statement, newest first.
  Stream<DocList<FinanceTransaction>> watchStatementPayments(String statementId);

  /// Shared expenses and incomes of a third party and the settlements with them, newest first.
  Stream<DocList<FinanceTransaction>> watchThirdPartyTransactions(String thirdPartyId);

  /// Everything waiting for the owner, oldest first.
  Stream<DocList<FinanceTransaction>> watchPending();

  /// What a recurring transaction created, whatever its status, newest first.
  Stream<DocList<FinanceTransaction>> watchOccurrences(String recurringId);

  /// Null while nothing was recorded in [month].
  Stream<FinanceMonthSummary?> watchSummary(YearMonth month);

  /// Id for an entity that is created together with its first transaction.
  String newEntityId();

  /// Returns the id of the transaction. [newStatement] is a statement in [effects] that does not exist
  /// yet; [newEntity] is the document of `tx.entityId` when it does not exist yet.
  /// [learned] goes to the entity when it exists already.
  String create(
    FinanceTransaction tx,
    LedgerEffects effects, {
    NewStatement? newStatement,
    FinanceEntity? newEntity,
    LearnedNif? learned,
  });

  /// [effects] is `-old + new`. Returns the transaction as it was written: the next change, or
  /// "Desfazer", starts from its version. The server refuses a change made from an old one.
  Doc<FinanceTransaction> update(
    Doc<FinanceTransaction> before,
    FinanceTransaction after,
    LedgerEffects effects, {
    NewStatement? newStatement,
    FinanceEntity? newEntity,
  });

  /// The receipt of a transaction is waiting to be sent to Google Drive. The worker takes it from here.
  void awaitReceipt(String id);

  /// The transaction no longer has a receipt, nor waits for one.
  void removeReceipt(String id);

  /// Brings the stored status of these statements up to date.
  void updateStatementStatus(Map<String, FinanceStatementStatus> statuses);

  /// Statistic of a rule that decided a category. Apart from the transaction, so a rule that was
  /// deleted on another device never refuses it.
  void countHit(String ruleId);

  /// Soft delete, audited (RF-FIN-20). Returns what [restore] needs.
  Doc<FinanceTransaction> delete(Doc<FinanceTransaction> tx, LedgerEffects effects);
  void restore(Doc<FinanceTransaction> tx, LedgerEffects effects);
}
