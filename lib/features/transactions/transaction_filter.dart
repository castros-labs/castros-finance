import 'package:castros_contracts/castros_contracts.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/ledger/ledger_actions.dart';

/// Filters of the month on screen. They run on the documents already loaded, so they read nothing.
final class TransactionFilter {
  const TransactionFilter({this.text = '', this.accountId, this.categoryId});

  /// Value of [categoryId] for "Por categorizar".
  static const uncategorized = '';

  final String text;
  final String? accountId;
  final String? categoryId;

  bool get isActive => text.trim().isNotEmpty || accountId != null || categoryId != null;

  TransactionFilter withText(String text) =>
      TransactionFilter(text: text, accountId: accountId, categoryId: categoryId);
  TransactionFilter withAccount(String? id) => TransactionFilter(text: text, accountId: id, categoryId: categoryId);
  TransactionFilter withCategory(String? id) => TransactionFilter(text: text, accountId: accountId, categoryId: id);

  bool matches(FinanceTransaction tx, LedgerSetup? setup) {
    if (accountId != null && tx.accountId != accountId && tx.toAccountId != accountId) return false;
    if (categoryId != null && (tx.categoryId ?? uncategorized) != categoryId) return false;
    final wanted = _plain(text.trim());
    if (wanted.isEmpty) return true;
    return [
      tx.description,
      tx.entityName,
      tx.notes,
      setup?.categories.find(tx.categoryId)?.value.name,
    ].any((value) => value != null && _plain(value).contains(wanted));
  }

  static const _accents = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', //
    'î': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };

  /// Case and accents do not matter.
  static String _plain(String text) => text.toLowerCase().split('').map((c) => _accents[c] ?? c).join();
}

class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.filter, required this.setup, required this.onChanged});

  final TransactionFilter filter;
  final LedgerSetup setup;
  final ValueChanged<TransactionFilter> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      spacing: 8,
      children: [
        _MenuChip(
          label: 'Conta',
          selected: filter.accountId,
          options: {for (final account in setup.accounts.docs) account.id: account.value.name},
          onSelected: (id) => onChanged(filter.withAccount(id)),
        ),
        _MenuChip(
          label: 'Categoria',
          selected: filter.categoryId,
          options: {
            TransactionFilter.uncategorized: 'Por categorizar',
            for (final category in setup.categories.docs) category.id: category.value.name,
          },
          onSelected: (id) => onChanged(filter.withCategory(id)),
        ),
      ],
    ),
  );
}

/// Chip that opens the options; once something is chosen, it shows it and can be cleared.
class _MenuChip extends StatelessWidget {
  const _MenuChip({required this.label, required this.selected, required this.options, required this.onSelected});

  final String label;
  final String? selected;
  final Map<String, String> options;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      for (final MapEntry(key: id, value: name) in options.entries)
        MenuItemButton(onPressed: () => onSelected(id), child: Text(name)),
    ],
    builder: (context, menu, _) => InputChip(
      label: Text(selected == null ? label : options[selected] ?? label),
      selected: selected != null,
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      onDeleted: selected == null ? null : () => onSelected(null),
      deleteButtonTooltipMessage: 'Limpar',
    ),
  );
}
