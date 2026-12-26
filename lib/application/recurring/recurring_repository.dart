import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/doc.dart';

/// `recurring`: what repeats every month, and the pending transactions it creates.
abstract interface class RecurringRepository {
  /// The next one due comes first.
  Stream<DocList<FinanceRecurring>> watchRecurring();
  void create(FinanceRecurring recurring);
  void update(Doc<FinanceRecurring> before, FinanceRecurring after);

  /// The transactions it created stay.
  void delete(String id);

  /// Creates the transactions of the months in [occurrences] and moves [before] to [after], all at
  /// once. The server refuses a second one for the same month, whatever the device; what it already
  /// has is then taken from there, and the months still missing come out as due again.
  void createOccurrences(
    Doc<FinanceRecurring> before,
    FinanceRecurring after,
    Map<YearMonth, FinanceTransaction> occurrences,
  );

  /// Amount suggested next time. Apart from the transaction, so a template that was deleted on
  /// another device never refuses it.
  void rememberAmount(String id, Money amount);
}
