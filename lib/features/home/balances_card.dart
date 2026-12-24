import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/private_text.dart';
import '../../app/widgets/setup_tiles.dart';
import '../../application/doc.dart';
import '../../domain/home/balances.dart';
import 'home_section.dart';

/// "Disponível" and every account, side by side (RF-FIN-31, 38).
class BalancesCard extends StatelessWidget {
  const BalancesCard(this.accounts, {super.key, required this.month});

  final DocList<FinanceAccount> accounts;

  /// Month of the transactions that a tap opens.
  final YearMonth month;

  @override
  Widget build(BuildContext context) {
    final shown = [...accounts.docs.where((account) => !account.value.archived)];
    if (shown.isEmpty) {
      return const HomeSection(
        title: 'Saldos',
        children: [ListTile(title: Text('Ainda não há contas.'))],
      );
    }
    final available = availableBalance(accounts.docs.map((account) => account.value));
    final theme = Theme.of(context);
    return HomeSection(
      title: 'Saldos',
      children: [
        ListTile(
          title: const Text('Disponível'),
          subtitle: const Text('Numerário e contas à ordem'),
          trailing: PrivateText(
            PtFormat.money(available),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: available.isNegative ? theme.colorScheme.error : null,
            ),
          ),
          onTap: () => context.push(Routes.accounts),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final account in shown) _AccountCard(account, month: month)],
            ),
          ),
        ),
      ],
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.account, {required this.month});

  final Doc<FinanceAccount> account;
  final YearMonth month;

  @override
  Widget build(BuildContext context) {
    final value = account.value;
    final theme = Theme.of(context);
    final card = value.creditCard;
    return SizedBox(
      width: 192,
      child: Card.outlined(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            card == null ? Routes.transactionList(month: month, accountId: account.id) : Routes.card(account.id),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Icon(accountIcon(value.type), size: 20, color: accountColor(value) ?? theme.colorScheme.primary),
                    Expanded(child: Text(value.name, overflow: TextOverflow.ellipsis)),
                    if (account.pending) const PendingIcon(),
                  ],
                ),
                const SizedBox(height: 8),
                PrivateText(
                  PtFormat.money(value.balanceCents),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: value.balanceCents.isNegative ? theme.colorScheme.error : null,
                  ),
                ),
                if (card == null)
                  Text(FinanceStrings.accountType(value.type), style: theme.textTheme.bodySmall)
                else ...[
                  Text('Limite disponível', style: theme.textTheme.bodySmall),
                  PrivateText(PtFormat.money(card.limitCents + value.balanceCents), style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
