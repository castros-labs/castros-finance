import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/category_icons.dart';
import '../../app/widgets/feedback.dart';
import '../../application/setup/setup_repository.dart';
import '../../domain/setup/setup_rules.dart';

/// Creates a category, or changes the name and icon of one (RF-FIN-07).
class CategoryFormPage extends ConsumerWidget {
  const CategoryFormPage({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(categoriesProvider),
    builder: (context, categories) {
      final category = categories.find(id);
      if (id != null && category == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Esta categoria já não existe.')),
        );
      }
      return _CategoryForm(key: ValueKey(id), initial: category, categories: categories);
    },
  );
}

class _CategoryForm extends ConsumerStatefulWidget {
  const _CategoryForm({super.key, required this.initial, required this.categories});

  final Doc<FinanceCategory>? initial;
  final DocList<FinanceCategory> categories;

  @override
  ConsumerState<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends ConsumerState<_CategoryForm> {
  final _form = GlobalKey<FormState>();
  late final _before = widget.initial;
  late final _name = TextEditingController(text: _before?.value.name);
  late var _group = _before?.value.group ?? FinanceCategoryGroup.essentials;
  late var _icon = _before?.value.icon ?? 'label';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final actions = ref.read(setupActionsProvider);
    final name = _name.text.trim();
    final saved = await attempt(context, () async {
      if (_before case final before?) {
        actions.updateCategory(before, name: name, icon: _icon);
      } else {
        actions.createCategory(
          FinanceCategory(
            name: name,
            group: _group,
            kind: SetupRules.kindOf(_group),
            system: false,
            icon: _icon,
            order: SetupRules.nextOrder(widget.categories.docs.map((c) => c.value.order)),
            archived: false,
            schemaVersion: 1,
          ),
        );
      }
    });
    if (saved && mounted) context.pop();
  }

  Future<void> _archive(Doc<FinanceCategory> category) async {
    final done = await attempt(
      context,
      () async => ref.read(setupActionsProvider).updateCategory(category, archived: !category.value.archived),
    );
    if (done && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.categories.find(_before?.id);
    final isSystem = current?.value.system ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(current == null ? 'Nova categoria' : 'Editar categoria'),
        actions: [
          if (current != null && !isSystem)
            TextButton(
              onPressed: () => _archive(current),
              child: Text(current.value.archived ? FinanceStrings.unarchive : FinanceStrings.archive),
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nome', counterText: ''),
              validator: (text) => (text ?? '').trim().isEmpty ? FinanceStrings.required : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<FinanceCategoryGroup>(
              initialValue: _group,
              decoration: InputDecoration(
                labelText: 'Grupo',
                helperMaxLines: 3,
                helperText: switch ((current, isSystem)) {
                  (_, true) => 'Categoria do sistema: pode mudar o nome e o ícone, mas não arquivar.',
                  (null, _) => null,
                  _ => 'O grupo não muda depois de criar a categoria.',
                },
              ),
              items: [
                for (final group in FinanceCategoryGroup.values)
                  if (group != FinanceCategoryGroup.neutral || isSystem)
                    DropdownMenuItem(value: group, child: Text(FinanceStrings.categoryGroup(group))),
              ],
              onChanged: current == null ? (group) => _group = group ?? _group : null,
            ),
            const SizedBox(height: 24),
            Text('Ícone', style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final MapEntry(:key, value: (icon, label)) in categoryIcons.entries)
                  IconButton(
                    isSelected: key == _icon,
                    style: IconButton.styleFrom(
                      backgroundColor: key == _icon ? Theme.of(context).colorScheme.secondaryContainer : null,
                    ),
                    icon: Icon(icon, semanticLabel: label),
                    onPressed: () => setState(() => _icon = key),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text(FinanceStrings.save)),
          ],
        ),
      ),
    );
  }
}
