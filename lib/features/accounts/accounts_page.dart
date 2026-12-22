import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/setup_tiles.dart';
import '../../application/setup/setup_repository.dart';

/// Accounts and cards (RF-FIN-02…04).
class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contas e cartões'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.add),
            tooltip: 'Adicionar',
            onSelected: (route) => context.push(route),
            itemBuilder: (context) => const [
              PopupMenuItem(value: Routes.newAccount, child: Text('Conta')),
              PopupMenuItem(value: Routes.newCard, child: Text('Cartão de crédito')),
            ],
          ),
        ],
      ),
      body: AsyncDocs(
        value: ref.watch(accountsProvider),
        builder: (context, accounts) {
          final active = [...accounts.docs.where((a) => !a.value.archived)];
          final archived = [...accounts.docs.where((a) => a.value.archived)];
          if (accounts.docs.isEmpty && accounts.invalid == 0) {
            return const Center(child: Text('Ainda não há contas.'));
          }
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: InvalidNotice(accounts.invalid)),
              SliverReorderableList(
                itemCount: active.length,
                onReorderItem: (from, to) => _reorder(ref, active, from, to),
                itemBuilder: (context, index) => Material(
                  key: ValueKey(active[index].id),
                  type: MaterialType.transparency,
                  child: AccountTile(
                    active[index],
                    trailing: ReorderableDragStartListener(
                      index: index,
                      child: const Padding(padding: EdgeInsets.only(left: 12), child: Icon(Icons.drag_handle)),
                    ),
                  ),
                ),
              ),
              if (archived.isNotEmpty)
                SliverToBoxAdapter(
                  child: ExpansionTile(
                    title: Text('${FinanceStrings.archived} (${archived.length})'),
                    children: [for (final account in archived) AccountTile(account)],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _reorder(WidgetRef ref, List<Doc<FinanceAccount>> active, int from, int to) {
    final ids = [for (final account in active) account.id];
    ids.insert(to, ids.removeAt(from));
    ref.read(setupActionsProvider).reorderAccounts(ids);
  }
}
