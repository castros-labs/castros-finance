import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/new_transaction_button.dart';
import '../../app/widgets/setup_tiles.dart';
import '../../application/doc.dart';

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
}
