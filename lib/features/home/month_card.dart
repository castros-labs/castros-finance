import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/category_icons.dart';
import '../../app/widgets/private_text.dart';
import '../../domain/home/month_comparison.dart';
import '../../domain/ledger/transaction_flow.dart';
import 'home_section.dart';

/// "Este mês" against the same day of the previous one, from their summaries (RF-FIN-76).
class MonthCard extends ConsumerWidget {
  const MonthCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider).yearMonth;
    final comparison = ref.watch(monthComparisonProvider);
    final categories = ref.watch(categoriesProvider).value;
    final title = 'Este mês · ${FinanceStrings.monthName(month.month)}';
    if (comparison == null || categories == null) {
      return HomeSection(
        title: title,
        children: const [Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: LinearProgressIndicator())],
      );
    }

    final MonthComparison(:current, :previous) = comparison;
    final since = FinanceStrings.comparedDate(comparison.previousDate, isWholeMonth: comparison.isWholeMonth);
    final rate = current.savingsRatePct;
    final previousRate = previous?.savingsRatePct;
    final top = topCategories(
      ref.watch(summaryProvider(month)).value,
      isExpense: (id) => categories.find(id)?.value.kind == FinanceCategoryKind.expense,
    );

    Widget amount(String label, Money value, Money? before, TransactionFlow flow) => _Figure(
      label,
      PtFormat.money(value),
      comparison: before == null ? null : FinanceStrings.comparedAmount(value - before, since),
      onTap: () => context.push(Routes.transactionList(month: month, flow: flow)),
    );

    return HomeSection(
      title: title,
      children: [
        amount('Rendimentos', current.income, previous?.income, TransactionFlow.income),
        amount('Gastos', current.expense, previous?.expense, TransactionFlow.expense),
        if (current.hasActivity || (previous?.hasActivity ?? false))
          amount('Atividades', current.activity, previous?.activity, TransactionFlow.activity),
        _Figure(
          'Taxa de poupança',
          rate == null ? '—' : '$rate %',
          comparison: rate == null || previousRate == null
              ? null
              : FinanceStrings.comparedPoints(rate - previousRate, since),
          onTap: () => context.push(Routes.transactionList(month: month)),
        ),
        if (top.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Maiores gastos', style: Theme.of(context).textTheme.titleSmall),
          ),
        for (final (:categoryId, amount: spent) in top)
          ListTile(
            dense: true,
            leading: Icon(switch (categories.find(categoryId)) {
              final category? => categoryIcon(category.value.icon),
              null => Icons.help_outline,
            }),
            title: Text(categories.find(categoryId)?.value.name ?? FinanceStrings.uncategorized),
            trailing: PrivateText(PtFormat.money(spent), style: Theme.of(context).textTheme.bodyMedium),
            onTap: () => context.push(
              Routes.transactionList(month: month, flow: TransactionFlow.expense, categoryId: categoryId ?? ''),
            ),
          ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {required this.comparison, required this.onTap});

  final String label;
  final String value;

  /// Null when there is nothing to compare with.
  final String? comparison;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    subtitle: comparison == null ? null : PrivateText(comparison!),
    trailing: PrivateText(value, style: Theme.of(context).textTheme.titleMedium),
    onTap: onTap,
  );
}
