import 'package:castros_contracts/castros_contracts.dart';

/// What is missing to the next step, times the multiplier (docs/04-domain/round-up.md). Expenses only.
Money roundUpOf(Money amount, FinanceTransactionType type, FinanceRoundUp? terms, {bool skipped = false}) {
  if (type != FinanceTransactionType.expense || terms == null || !terms.enabled || skipped) return Money.zero;
  final rest = amount.cents % terms.stepCents.cents;
  return rest == 0 ? Money.zero : (terms.stepCents - Money(rest)) * terms.multiplier;
}
