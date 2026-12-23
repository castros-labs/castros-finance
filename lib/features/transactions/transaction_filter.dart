import 'package:castros_contracts/castros_contracts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/strings.dart';
import '../../application/ledger/ledger_actions.dart';

/// Filters of the month on screen. They run on the documents already loaded, so they read nothing.
final class TransactionFilter {
  const TransactionFilter({this.text = '', this.accountId, this.categoryId, this.thirdPartyId});

  /// Value of [categoryId] for "Por categorizar".
  static const uncategorized = '';

  final String text;
  final String? accountId;
  final String? categoryId;
  final String? thirdPartyId;

  bool get isActive => text.trim().isNotEmpty || accountId != null || categoryId != null || thirdPartyId != null;

  TransactionFilter withText(String text) =>
      TransactionFilter(text: text, accountId: accountId, categoryId: categoryId, thirdPartyId: thirdPartyId);
  TransactionFilter withAccount(String? id) =>
      TransactionFilter(text: text, accountId: id, categoryId: categoryId, thirdPartyId: thirdPartyId);
  TransactionFilter withCategory(String? id) =>
      TransactionFilter(text: text, accountId: accountId, categoryId: id, thirdPartyId: thirdPartyId);
  TransactionFilter withThirdParty(String? id) =>
      TransactionFilter(text: text, accountId: accountId, categoryId: categoryId, thirdPartyId: id);

  bool matches(FinanceTransaction tx, LedgerSetup? setup) {
    if (accountId != null && tx.accountId != accountId && tx.toAccountId != accountId) return false;
    if (categoryId != null && (tx.categoryId ?? uncategorized) != categoryId) return false;
    if (thirdPartyId != null && tx.thirdParty?.thirdPartyId != thirdPartyId) return false;
    final wanted = normalizeText(text);
    if (wanted.isEmpty) return true;
    return [
      tx.description,
      tx.entityName,
      tx.notes,
      setup?.categories.find(tx.categoryId)?.value.name,
      setup?.thirdParties.find(tx.thirdParty?.thirdPartyId)?.value.name,
    ].any((value) => value != null && normalizeText(value).contains(wanted));
  }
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
            TransactionFilter.uncategorized: FinanceStrings.uncategorized,
            for (final category in setup.categories.docs) category.id: category.value.name,
          },
          onSelected: (id) => onChanged(filter.withCategory(id)),
        ),
        if (setup.thirdParties.docs.isNotEmpty)
          _MenuChip(
            label: 'Terceiro',
            selected: filter.thirdPartyId,
            options: {for (final person in setup.thirdParties.docs) person.id: person.value.name},
            onSelected: (id) => onChanged(filter.withThirdParty(id)),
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
