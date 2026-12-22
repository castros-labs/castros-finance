import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/setup_tiles.dart';
import '../../application/setup/setup_repository.dart';

/// Payment methods (RF-FIN-05).
class MethodsPage extends ConsumerWidget {
  const MethodsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value;
    final defaultId = ref.watch(settingsProvider).value?.value.defaultPaymentMethodId;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Métodos de pagamento'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Adicionar método',
            onPressed: () => context.push(Routes.newMethod),
          ),
        ],
      ),
      body: AsyncDocs(
        value: ref.watch(methodsProvider),
        builder: (context, methods) {
          final active = [...methods.docs.where((m) => !m.value.archived)];
          final archived = [...methods.docs.where((m) => m.value.archived)];
          if (methods.docs.isEmpty && methods.invalid == 0) {
            return const Center(child: Text('Ainda não há métodos de pagamento.'));
          }
          MethodTile tile(Doc<FinancePaymentMethod> method, {Widget? trailing}) => MethodTile(
            method,
            account: accounts?.find(method.value.accountId)?.value,
            isDefault: method.id == defaultId,
            trailing: trailing,
          );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: InvalidNotice(methods.invalid)),
              SliverReorderableList(
                itemCount: active.length,
                onReorderItem: (from, to) {
                  final ids = [for (final method in active) method.id];
                  ids.insert(to, ids.removeAt(from));
                  ref.read(setupActionsProvider).reorderMethods(ids);
                },
                itemBuilder: (context, index) => Material(
                  key: ValueKey(active[index].id),
                  type: MaterialType.transparency,
                  child: tile(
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
                    title: Text('Arquivados (${archived.length})'),
                    children: [for (final method in archived) tile(method)],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
