import 'package:castros_contracts/castros_contracts.dart';

import '../doc.dart';

/// `recurring`: what repeats every month, and the pending transactions it creates.
abstract interface class RecurringRepository {
  /// The next one due comes first.
  Stream<DocList<FinanceRecurring>> watchRecurring();
  void create(FinanceRecurring recurring);
  void update(Doc<FinanceRecurring> before, FinanceRecurring after);

  /// The transactions it created stay.
  void delete(String id);

  /// Creates the transaction of [month] and moves [before] to [after], once: the server refuses a
  /// second one for the same month, whatever the device.
  void createOccurrence(
    Doc<FinanceRecurring> before,
    FinanceRecurring after, {
    required YearMonth month,
    required FinanceTransaction transaction,
  });

  /// Amount suggested next time. Apart from the transaction, so a template that was deleted on
  /// another device never refuses it.
  void rememberAmount(String id, Money amount);
}
