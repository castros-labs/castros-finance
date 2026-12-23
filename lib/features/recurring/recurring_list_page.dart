import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/category_icons.dart';
import '../../app/widgets/reminder_notice.dart';
import '../../app/widgets/transaction_tile.dart';
import '../../application/doc.dart';
import '../../application/recurring/recurring_actions.dart';
import '../../domain/recurring/recurring_rules.dart';

/// What repeats every month (RF-FIN-18). The next one due comes first.
class RecurringListPage extends ConsumerWidget {
  const RecurringListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text(FinanceStrings.recurring),
      actions: [
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: 'Adicionar recorrente',
          onPressed: () => context.push(Routes.newRecurring),
        ),
      ],
    ),
    body: AsyncDocs(
      value: ref.watch(recurringProvider),
      builder: (context, recurring) {
        if (recurring.docs.isEmpty && recurring.invalid == 0) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Ainda não há recorrentes. Adicione a renda, uma subscrição ou o ordenado: no dia certo, '
                'a app põe o movimento nos pendentes para confirmar.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final stopped = [...recurring.docs.where((item) => !item.value.active)];
        return ListView(
          children: [
            const ReminderNotice('Lembretes desligados'),
            InvalidNotice(recurring.invalid),
            for (final item in recurring.docs)
              if (item.value.active) _RecurringTile(item),
            if (stopped.isNotEmpty)
              ExpansionTile(
                title: Text('Parados (${stopped.length})'),
                children: [for (final item in stopped) _RecurringTile(item)],
              ),
          ],
        );
      },
    ),
  );
}

class _RecurringTile extends ConsumerWidget {
  const _RecurringTile(this.recurring);

  final Doc<FinanceRecurring> recurring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(ledgerSetupProvider);
    final value = recurring.value;
    final template = value.template;
    final theme = Theme.of(context);
    final toReview = ref.watch(recurringToReviewProvider).contains(recurring.id);
    final category = setup?.categories.find(template.categoryId)?.value;
    final left = RecurringRules.remaining(value.nextDueDate, value.endMonth);
    return ListTile(
      leading: Icon(
        category == null ? Icons.help_outline : categoryIcon(category.icon),
        color: theme.colorScheme.primary,
      ),
      title: Row(
        children: [
          Flexible(child: Text(template.entityName ?? template.description, overflow: TextOverflow.ellipsis)),
          if (recurring.pending) const PendingIcon(),
        ],
      ),
      subtitle: toReview
          ? Text('Por rever: usa algo arquivado ou apagado', style: TextStyle(color: theme.colorScheme.error))
          : Text(
              value.active
                  ? [
                      'próximo ${PtFormat.date(value.nextDueDate)}',
                      if (left != null) FinanceStrings.left(left),
                      if (value.variableAmount) 'valor varia',
                    ].join(' · ')
                  : RecurringRules.hasEnded(value)
                  ? 'Terminou em ${FinanceStrings.month(value.endMonth!)}'
                  : 'Parado',
            ),
      trailing: setup == null
          ? null
          : Text(
              signedAmount(RecurringActions.occurrence(recurring, value.nextDueDate, setup)),
              style: theme.textTheme.titleMedium,
            ),
      onTap: () => context.push(Routes.recurringItem(recurring.id)),
    );
  }
}
