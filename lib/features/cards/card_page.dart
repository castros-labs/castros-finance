import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../domain/ledger/statements.dart';
import '../../domain/setup/setup_rules.dart';

/// Debt, limit and statements of a card (RF-FIN-29…33).
class CardPage extends ConsumerWidget {
  const CardPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(accountsProvider),
    builder: (context, accounts) {
      final account = accounts.find(id);
      final card = account?.value.creditCard;
      if (account == null || card == null) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(child: Text(FinanceStrings.issue(SetupIssue.accountNotFound))),
        );
      }
      final bills = ref.watch(cardBillsProvider)?[id];
      return Scaffold(
        appBar: AppBar(
          title: Text(account.value.name),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar cartão',
              onPressed: () => context.push(Routes.account(id)),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _Limit(account.value, card),
            if (account.value.balanceCents.isNegative)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: FilledButton.icon(
                  onPressed: () => context.push(Routes.payCard(id)),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Pagar cartão'),
                ),
              ),
            const _ReminderNotice(),
            if (!account.value.openingBalanceCents.isZero && card.openingStatementId == null)
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('A dívida na abertura ainda não está num extrato'),
                subtitle: const Text('Toque aqui e guarde o cartão para a juntar.'),
                onTap: () => context.push(Routes.account(id)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Extratos', style: Theme.of(context).textTheme.titleSmall),
            ),
            InvalidNotice(ref.watch(statementsProvider).value?.invalid ?? 0),
            if (bills == null)
              const Center(child: CircularProgressIndicator())
            else ...[
              for (final bill in bills.reversed)
                if (!bill.isEmpty) _BillTile(accountId: id, bill: bill),
              if (bills.every((bill) => bill.isEmpty))
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Ainda não há compras neste cartão.', textAlign: TextAlign.center),
                ),
            ],
          ],
        ),
      );
    },
  );
}

/// Debt and available limit, with a warning above 80% (RF-FIN-31).
class _Limit extends StatelessWidget {
  const _Limit(this.account, this.card);

  final FinanceAccount account;
  final FinanceCreditCard card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balance = account.balanceCents;
    final limit = card.limitCents;
    final isHigh = StatementRules.isUsageHigh(balance, limit);
    final color = isHigh ? theme.colorScheme.error : theme.colorScheme.primary;
    // For the width of the bar only.
    final usage = balance.isNegative && limit.isPositive ? (-balance.cents / limit.cents).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(balance.isPositive ? 'Crédito a seu favor' : 'Dívida', style: theme.textTheme.labelLarge),
          Text(PtFormat.money(balance.isPositive ? balance : -balance), style: theme.textTheme.headlineMedium),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: usage, minHeight: 8, color: color, semanticsLabel: 'Limite usado'),
          const SizedBox(height: 8),
          Text('Disponível ${PtFormat.money(limit + balance)} de ${PtFormat.money(limit)}'),
          if (isHigh)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(Icons.warning_amber, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Já usou mais de 80% do limite.', style: TextStyle(color: color)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Only while Android does not let the app show reminders.
class _ReminderNotice extends ConsumerWidget {
  const _ReminderNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(alertsAllowedProvider).value ?? true) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.notifications_off_outlined),
      title: const Text('Lembrete de pagamento desligado'),
      subtitle: const Text('Toque para permitir as notificações da Finance.'),
      onTap: () async {
        final scheduler = ref.read(alertSchedulerProvider);
        // Android stops asking after two refusals.
        if (!await scheduler.requestPermission()) await scheduler.openSettings();
        ref.invalidate(alertsAllowedProvider);
      },
    );
  }
}

class _BillTile extends StatelessWidget {
  const _BillTile({required this.accountId, required this.bill});

  final String accountId;
  final CardBill bill;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(statementIcon(bill.status), color: bill.isToPay ? scheme.error : scheme.primary),
      title: Text(FinanceStrings.statement(bill.statement.accountingMonth)),
      subtitle: Text(
        [
          FinanceStrings.statementStatus(bill.status),
          if (bill.due.isPositive) 'dia de pagamento ${PtFormat.date(bill.paymentDate)}',
        ].join(' · '),
      ),
      trailing: Text(
        PtFormat.money(bill.due.isPositive ? bill.due : bill.statement.totalCents),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: bill.isToPay ? scheme.error : null),
      ),
      onTap: () => context.push(Routes.statement(accountId, bill.id)),
    );
  }
}

IconData statementIcon(FinanceStatementStatus status) => switch (status) {
  FinanceStatementStatus.open => Icons.hourglass_top,
  FinanceStatementStatus.closed => Icons.error_outline,
  FinanceStatementStatus.paid => Icons.check_circle_outline,
};
