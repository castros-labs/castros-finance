import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/new_transaction_button.dart';
import '../../app/widgets/pending_list.dart';
import '../../app/widgets/setup_tiles.dart';
import '../../application/doc.dart';
import '../../domain/ledger/statements.dart';

/// Balances of the accounts. The whole "Hoje" screen arrives later in R1 (RF-FIN-38, 76).
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final setupPending = settings != null && settings.value.onboardingCompletedAt == null;
    return Scaffold(
      appBar: AppBar(title: const Text("Castro's Finance")),
      floatingActionButton: const NewTransactionButton(),
      body: AsyncDocs<DocList<FinanceAccount>>(
        value: ref.watch(accountsProvider),
        builder: (context, accounts) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            if (setupPending)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: ListTile(
                  leading: const Icon(Icons.checklist),
                  title: const Text('Continuar configuração'),
                  subtitle: const Text('Contas, cartões, métodos de pagamento e categorias'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.onboarding),
                ),
              ),
            const PendingSection(),
            ..._toPay(context, ref, accounts),
            InvalidNotice(accounts.invalid),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Saldos', style: Theme.of(context).textTheme.titleSmall),
            ),
            for (final account in accounts.docs)
              if (!account.value.archived) AccountTile(account),
            if (accounts.docs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text('Ainda não há contas.', textAlign: TextAlign.center),
              ),
          ],
        ),
      ),
    );
  }

  /// Closed statements with debt, until they are paid (RF-FIN-33).
  List<Widget> _toPay(BuildContext context, WidgetRef ref, DocList<FinanceAccount> accounts) {
    final bills = ref.watch(cardBillsProvider) ?? const {};
    final scheme = Theme.of(context).colorScheme;
    final tiles = [
      for (final account in accounts.docs)
        if (!account.value.archived)
          for (final bill in bills[account.id] ?? const <CardBill>[])
            if (bill.isToPay)
              ListTile(
                leading: Icon(Icons.credit_card, color: scheme.error),
                title: Text('Extrato ${account.value.name}'),
                subtitle: Text('${FinanceStrings.month(bill.statement.accountingMonth)} · a pagar'),
                trailing: Text(
                  PtFormat.money(bill.due),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.error),
                ),
                onTap: () => context.push(Routes.card(account.id)),
              ),
    ];
    if (tiles.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text('Por pagar', style: Theme.of(context).textTheme.titleSmall),
      ),
      ...tiles,
    ];
  }
}
