import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/category_icons.dart';
import '../../application/setup/setup_repository.dart';

/// Categories by group (RF-FIN-07). Reordering stays inside a group.
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categorias'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Adicionar categoria',
            onPressed: () => context.push(Routes.newCategory),
          ),
        ],
      ),
      body: AsyncDocs(
        value: ref.watch(categoriesProvider),
        builder: (context, categories) {
          final active = [...categories.docs.where((c) => !c.value.archived)];
          final archived = [...categories.docs.where((c) => c.value.archived)];
          if (categories.docs.isEmpty && categories.invalid == 0) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Ainda não há categorias. As 23 iniciais são criadas na configuração inicial.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: InvalidNotice(categories.invalid)),
              for (final group in FinanceCategoryGroup.values)
                ..._group(context, ref, group, [...active.where((c) => c.value.group == group)], active),
              if (archived.isNotEmpty)
                SliverToBoxAdapter(
                  child: ExpansionTile(
                    title: Text('${FinanceStrings.archived} (${archived.length})'),
                    children: [for (final category in archived) _CategoryTile(category)],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _group(
    BuildContext context,
    WidgetRef ref,
    FinanceCategoryGroup group,
    List<Doc<FinanceCategory>> items,
    List<Doc<FinanceCategory>> all,
  ) => [
    if (items.isNotEmpty)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(FinanceStrings.categoryGroup(group), style: Theme.of(context).textTheme.titleSmall),
        ),
      ),
    SliverReorderableList(
      itemCount: items.length,
      onReorderItem: (from, to) {
        final moved = [...items];
        moved.insert(to, moved.removeAt(from));
        // The order is one sequence for all groups, so the other groups keep their places.
        final next = moved.iterator;
        ref.read(setupActionsProvider).reorderCategories([
          for (final category in all)
            if (category.value.group == group) (next..moveNext()).current.id else category.id,
        ]);
      },
      itemBuilder: (context, index) => Material(
        key: ValueKey(items[index].id),
        type: MaterialType.transparency,
        child: _CategoryTile(
          items[index],
          trailing: ReorderableDragStartListener(index: index, child: const Icon(Icons.drag_handle)),
        ),
      ),
    ),
  ];
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(this.category, {this.trailing});

  final Doc<FinanceCategory> category;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(categoryIcon(category.value.icon), color: Theme.of(context).colorScheme.primary),
    title: Row(
      children: [
        Flexible(child: Text(category.value.name, overflow: TextOverflow.ellipsis)),
        if (category.pending) const PendingIcon(),
      ],
    ),
    trailing: trailing,
    onTap: () => context.push(Routes.category(category.id)),
  );
}
