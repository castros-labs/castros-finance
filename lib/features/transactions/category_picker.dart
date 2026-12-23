import 'package:castros_contracts/castros_contracts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/strings.dart';
import '../../app/widgets/category_icons.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/ledger/transaction_rules.dart';

/// Categories that suit [type], by group. Null when closed without choosing; `id` is null for
/// "Por categorizar".
Future<({String? id})?> pickCategory(
  BuildContext context,
  LedgerSetup setup,
  FinanceTransactionType type,
  String? selected,
) => showModalBottomSheet<({String? id})>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    maxChildSize: 0.95,
    builder: (context, scroll) => ListView(
      controller: scroll,
      children: [
        for (final group in FinanceCategoryGroup.values) ..._group(context, setup, type, selected, group),
        ListTile(
          leading: const Icon(Icons.help_outline),
          title: const Text(FinanceStrings.uncategorized),
          selected: selected == null,
          onTap: () => Navigator.pop(context, (id: null)),
        ),
      ],
    ),
  ),
);

List<Widget> _group(
  BuildContext context,
  LedgerSetup setup,
  FinanceTransactionType type,
  String? selected,
  FinanceCategoryGroup group,
) {
  final categories = [
    for (final category in setup.categories.docs)
      if (category.value.group == group &&
          !category.value.archived &&
          TransactionRules.allowsCategory(type, category.value.kind))
        category,
  ];
  if (categories.isEmpty) return const [];
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(FinanceStrings.categoryGroup(group), style: Theme.of(context).textTheme.titleSmall),
    ),
    for (final category in categories)
      ListTile(
        leading: Icon(categoryIcon(category.value.icon)),
        title: Text(category.value.name),
        selected: category.id == selected,
        onTap: () => Navigator.pop(context, (id: category.id)),
      ),
  ];
}
