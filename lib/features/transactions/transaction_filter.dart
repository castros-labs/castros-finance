import 'package:castros_contracts/castros_contracts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/strings.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/ledger/transaction_flow.dart';

/// Filters of the month on screen. They run on the documents already loaded, so they read nothing.
final class TransactionFilter {
  const TransactionFilter({
    this.text = '',
    this.flow,
    this.accountId,
    this.categoryId,
    this.thirdPartyId,
    this.hasRoundUp = false,
  });

  /// From the address written by `Routes.transactionList`.
  factory TransactionFilter.fromQuery(Map<String, String> query) => TransactionFilter(
    flow: TransactionFlow.values.asNameMap()[query['tipo']],
    accountId: query['conta'],
    categoryId: query['categoria'],
    hasRoundUp: query.containsKey('roundup'),
  );

  /// Value of [categoryId] for "Por categorizar".
  static const uncategorized = '';

  final String text;
  final TransactionFlow? flow;
  final String? accountId;
  final String? categoryId;
  final String? thirdPartyId;
  final bool hasRoundUp;

  bool get isActive =>
      text.trim().isNotEmpty ||
      flow != null ||
      accountId != null ||
      categoryId != null ||
      thirdPartyId != null ||
      hasRoundUp;

  /// The functions tell "leave it" (null) from "clear it" (returns null).
  TransactionFilter copyWith({
    String? text,
    TransactionFlow? Function()? flow,
    String? Function()? accountId,
    String? Function()? categoryId,
    String? Function()? thirdPartyId,
    bool? hasRoundUp,
  }) => TransactionFilter(
    text: text ?? this.text,
    flow: flow == null ? this.flow : flow(),
    accountId: accountId == null ? this.accountId : accountId(),
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    thirdPartyId: thirdPartyId == null ? this.thirdPartyId : thirdPartyId(),
    hasRoundUp: hasRoundUp ?? this.hasRoundUp,
  );

  bool matches(FinanceTransaction tx, LedgerSetup? setup) {
    final category = setup?.categories.find(tx.categoryId)?.value;
    if (flow != null && TransactionFlow.of(tx, category?.kind) != flow) return false;
    if (hasRoundUp && !(tx.roundUp?.cents.isPositive ?? false)) return false;
    if (accountId != null && tx.accountId != accountId && tx.toAccountId != accountId) return false;
    if (categoryId != null && (tx.categoryId ?? uncategorized) != categoryId) return false;
    if (thirdPartyId != null && tx.thirdParty?.thirdPartyId != thirdPartyId) return false;
    final wanted = normalizeText(text);
    if (wanted.isEmpty) return true;
    return [
      tx.description,
      tx.entityName,
      tx.notes,
      category?.name,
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
          label: 'Tipo',
          selected: filter.flow?.name,
          options: {for (final flow in TransactionFlow.values) flow.name: FinanceStrings.transactionFlow(flow)},
          onSelected: (name) => onChanged(filter.copyWith(flow: () => TransactionFlow.values.asNameMap()[name])),
        ),
        _MenuChip(
          label: 'Conta',
          selected: filter.accountId,
          options: {for (final account in setup.accounts.docs) account.id: account.value.name},
          onSelected: (id) => onChanged(filter.copyWith(accountId: () => id)),
        ),
        _MenuChip(
          label: 'Categoria',
          selected: filter.categoryId,
          options: {
            TransactionFilter.uncategorized: FinanceStrings.uncategorized,
            for (final category in setup.categories.docs) category.id: category.value.name,
          },
          onSelected: (id) => onChanged(filter.copyWith(categoryId: () => id)),
        ),
        if (setup.thirdParties.docs.isNotEmpty)
          _MenuChip(
            label: 'Terceiro',
            selected: filter.thirdPartyId,
            options: {for (final person in setup.thirdParties.docs) person.id: person.value.name},
            onSelected: (id) => onChanged(filter.copyWith(thirdPartyId: () => id)),
          ),
        if (filter.hasRoundUp || setup.methods.docs.any((method) => method.value.roundUp?.enabled ?? false))
          FilterChip(
            label: const Text('Com Round Up'),
            selected: filter.hasRoundUp,
            onSelected: (selected) => onChanged(filter.copyWith(hasRoundUp: selected)),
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
