import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/feedback.dart';
import '../../app/widgets/transaction_tile.dart';
import '../../application/doc.dart';
import '../../application/recurring/recurring_actions.dart';
import '../../domain/recurring/recurring_rules.dart';

/// One recurring transaction and everything it created: confirmed, pending and skipped (RF-FIN-18).
class RecurringPage extends ConsumerWidget {
  const RecurringPage(this.id, {super.key});

  final String id;

  Future<void> _setActive(BuildContext context, WidgetRef ref, Doc<FinanceRecurring> item) =>
      attempt(context, () async => ref.read(recurringActionsProvider).setActive(item, active: !item.value.active));

  Future<void> _delete(BuildContext context, WidgetRef ref, Doc<FinanceRecurring> item) async {
    final confirmed = await confirm(
      context,
      title: 'Apagar recorrente?',
      body: 'Deixa de se repetir. Os movimentos já criados ficam como estão, incluindo os pendentes.',
      action: FinanceStrings.delete,
    );
    if (!confirmed || !context.mounted) return;
    ref.read(recurringActionsProvider).delete(item.id);
    context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(recurringProvider),
    builder: (context, recurring) {
      final item = recurring.find(id);
      if (item == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Este recorrente já não existe.')),
        );
      }
      final value = item.value;
      final theme = Theme.of(context);
      final setup = ref.watch(ledgerSetupProvider);
      final left = RecurringRules.remaining(value.nextDueDate, value.endMonth);
      return Scaffold(
        appBar: AppBar(
          title: Text(value.template.entityName ?? value.template.description),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar recorrente',
              onPressed: () => context.push(Routes.editRecurring(id)),
            ),
            PopupMenuButton<Future<void> Function(BuildContext, WidgetRef, Doc<FinanceRecurring>)>(
              onSelected: (action) => action(context, ref, item),
              itemBuilder: (context) => [
                PopupMenuItem(value: _setActive, child: Text(value.active ? 'Parar' : 'Voltar a repetir')),
                PopupMenuItem(value: _delete, child: const Text(FinanceStrings.delete)),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (setup != null)
                    Text(
                      signedAmount(RecurringActions.occurrence(item, value.nextDueDate, setup)),
                      style: theme.textTheme.headlineMedium,
                    ),
                  Text(
                    value.active
                        ? [
                            'Dia ${value.dayOfMonth} de cada mês',
                            'próximo ${PtFormat.date(value.nextDueDate)}',
                            if (left != null) FinanceStrings.left(left),
                            if (value.variableAmount) 'valor varia',
                          ].join(' · ')
                        : RecurringRules.hasEnded(value)
                        ? 'Terminou em ${FinanceStrings.month(value.endMonth!)}.'
                        : 'Parado: não cria movimentos.',
                  ),
                ],
              ),
            ),
            if (ref.watch(recurringToReviewProvider).contains(id))
              ListTile(
                leading: Icon(Icons.warning_amber, color: theme.colorScheme.error),
                title: const Text('Por rever'),
                subtitle: const Text(
                  'Usa uma conta, um método, uma categoria ou uma pessoa que já não está disponível. '
                  'Até escolher outra, não cria movimentos.',
                ),
                onTap: () => context.push(Routes.editRecurring(id)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Histórico', style: theme.textTheme.titleSmall),
            ),
            AsyncDocs(
              value: ref.watch(occurrencesProvider(id)),
              builder: (context, transactions) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InvalidNotice(transactions.invalid),
                  for (final tx in transactions.docs) TransactionTile(tx, setup: setup, showsDate: true),
                  if (transactions.docs.isEmpty)
                    const Padding(padding: EdgeInsets.all(16), child: Text('Ainda não criou nenhum movimento.')),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
