import 'package:castros_contracts/castros_contracts.dart';

/// Which total of the month a transaction adds to (docs/04-domain/transactions-and-third-parties.md).
enum TransactionFlow {
  income,
  expense,
  activity,

  /// Transfers, payments, settlements, investments and the bridge.
  neutral;

  /// [kind] is the one of its category; null while it has none.
  static TransactionFlow of(FinanceTransaction tx, FinanceCategoryKind? kind) => switch ((tx.type, kind)) {
    (_, FinanceCategoryKind.neutral) => neutral,
    (_, FinanceCategoryKind.activity) => activity,
    (FinanceTransactionType.income, _) => income,
    (FinanceTransactionType.expense, _) => expense,
    _ => neutral,
  };
}
