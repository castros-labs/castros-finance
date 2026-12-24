import 'package:castros_contracts/castros_contracts.dart';

/// "Disponível": what can be spent today. Savings, investments and card debt are left out.
bool isAvailable(FinanceAccount account) =>
    !account.archived && (account.type == FinanceAccountType.cash || account.type == FinanceAccountType.checking);

Money availableBalance(Iterable<FinanceAccount> accounts) =>
    Money.sum(accounts.where(isAvailable).map((account) => account.balanceCents));
