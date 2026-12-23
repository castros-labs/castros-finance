import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../application/doc.dart';

/// Who owes whom (RF-FIN-17).
class ThirdPartiesPage extends ConsumerWidget {
  const ThirdPartiesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Terceiros'),
      actions: [
        IconButton(
          icon: const Icon(Icons.person_add_outlined),
          tooltip: 'Adicionar pessoa',
          onPressed: () => context.push(Routes.newThirdParty),
        ),
      ],
    ),
    body: AsyncDocs(
      value: ref.watch(thirdPartiesProvider),
      builder: (context, people) {
        if (people.docs.isEmpty && people.invalid == 0) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Ainda não há pessoas. Adicione alguém com quem divide despesas ou tem contas a acertar.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        // An edit of an old transaction can bring a balance back: whoever has one stays in sight.
        final archived = [...people.docs.where((person) => person.value.archived && person.value.balanceCents.isZero)];
        return ListView(
          children: [
            InvalidNotice(people.invalid),
            for (final person in people.docs)
              if (!archived.contains(person)) _PersonTile(person),
            if (archived.isNotEmpty)
              ExpansionTile(
                title: Text('Arquivados (${archived.length})'),
                children: [for (final person in archived) _PersonTile(person)],
              ),
          ],
        );
      },
    ),
  );
}

class _PersonTile extends StatelessWidget {
  const _PersonTile(this.person);

  final Doc<FinanceThirdParty> person;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balance = person.value.balanceCents;
    return ListTile(
      leading: Icon(Icons.person_outline, color: theme.colorScheme.primary),
      title: Row(
        children: [
          Flexible(child: Text(person.value.name, overflow: TextOverflow.ellipsis)),
          if (person.pending) const PendingIcon(),
        ],
      ),
      trailing: Text(
        FinanceStrings.thirdPartyBalance(balance),
        style: theme.textTheme.titleMedium?.copyWith(color: balance.isNegative ? theme.colorScheme.error : null),
      ),
      onTap: () => context.push(Routes.thirdParty(person.id)),
    );
  }
}
