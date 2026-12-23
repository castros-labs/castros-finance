import 'package:castros_contracts/castros_contracts.dart';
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

/// Balance and history with one person, and "Registar acerto" (RF-FIN-16, 17).
class ThirdPartyPage extends ConsumerWidget {
  const ThirdPartyPage(this.id, {super.key});

  final String id;

  Future<void> _archive(BuildContext context, WidgetRef ref, Doc<FinanceThirdParty> person) => attempt(
    context,
    () async => ref.read(thirdPartyActionsProvider).setArchived(person, archived: !person.value.archived),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref, Doc<FinanceThirdParty> person) async {
    final confirmed = await confirm(
      context,
      title: 'Apagar pessoa?',
      body: '«${person.value.name}» é apagada de vez. Só é possível se nunca tiver tido movimentos.',
      action: FinanceStrings.delete,
    );
    if (!confirmed || !context.mounted) return;
    final deleted = await attempt(context, () => ref.read(thirdPartyActionsProvider).delete(person.id));
    if (deleted && context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(thirdPartiesProvider),
    builder: (context, people) {
      final person = people.find(id);
      if (person == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Esta pessoa já não existe.')),
        );
      }
      final theme = Theme.of(context);
      final balance = person.value.balanceCents;
      final opening = person.value.openingBalanceCents;
      final setup = ref.watch(ledgerSetupProvider);
      return Scaffold(
        appBar: AppBar(
          title: Text(person.value.name),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar pessoa',
              onPressed: () => context.push(Routes.editThirdParty(id)),
            ),
            PopupMenuButton<Future<void> Function(BuildContext, WidgetRef, Doc<FinanceThirdParty>)>(
              onSelected: (action) => action(context, ref, person),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _archive,
                  child: Text(person.value.archived ? FinanceStrings.unarchive : FinanceStrings.archive),
                ),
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
                  Text(
                    FinanceStrings.thirdPartyBalance(balance),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: balance.isNegative ? theme.colorScheme.error : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push(Routes.newSettlement(id)),
                      icon: const Icon(Icons.handshake_outlined),
                      label: const Text(FinanceStrings.settle),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Histórico', style: theme.textTheme.titleSmall),
            ),
            AsyncDocs(
              value: ref.watch(thirdPartyTransactionsProvider(id)),
              builder: (context, transactions) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InvalidNotice(transactions.invalid),
                  for (final tx in transactions.docs) TransactionTile(tx, setup: setup, showsDate: true),
                  if (!opening.isZero)
                    ListTile(
                      leading: const Icon(Icons.flag_outlined),
                      title: const Text('Saldo inicial'),
                      trailing: Text(FinanceStrings.thirdPartyBalance(opening), style: theme.textTheme.titleMedium),
                    ),
                  if (transactions.docs.isEmpty && opening.isZero)
                    const Padding(padding: EdgeInsets.all(16), child: Text('Ainda não há movimentos com esta pessoa.')),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
