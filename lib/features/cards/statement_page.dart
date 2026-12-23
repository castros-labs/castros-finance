import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/transaction_tile.dart';
import '../../application/doc.dart';
import '../../domain/ledger/statements.dart';

/// One statement: amounts, transactions and payments (RF-FIN-29…32).
class StatementPage extends ConsumerWidget {
  const StatementPage({super.key, required this.accountId, required this.id});

  final String accountId;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(cardBillsProvider)?[accountId];
    final bill = bills?.where((bill) => bill.id == id).firstOrNull;
    if (bill == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: bills == null ? const CircularProgressIndicator() : const Text('Este extrato já não existe.'),
        ),
      );
    }
    final setup = ref.watch(ledgerSetupProvider);
    final account = setup?.accounts.find(accountId)?.value;
    final hasOpening = account?.creditCard?.openingStatementId == id;
    return Scaffold(
      appBar: AppBar(title: Text(FinanceStrings.statement(bill.statement.accountingMonth))),
      body: AsyncDocs(
        value: ref.watch(statementTransactionsProvider(id)),
        builder: (context, transactions) => AsyncDocs(
          value: ref.watch(statementPaymentsProvider(id)),
          builder: (context, payments) => ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _Amounts(bill),
              if (bill.due.isPositive)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: FilledButton.icon(
                    onPressed: () => context.push(Routes.payCard(accountId)),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Pagar cartão'),
                  ),
                ),
              InvalidNotice(transactions.invalid + payments.invalid),
              const _Title('Movimentos'),
              for (final tx in transactions.docs) TransactionTile(tx, setup: setup),
              if (hasOpening)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('Dívida na abertura'),
                  subtitle: Text(PtFormat.date(account!.openingDate)),
                  trailing: Text(
                    PtFormat.money(account.openingBalanceCents),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              if (transactions.docs.isEmpty && !hasOpening)
                const Padding(padding: EdgeInsets.all(16), child: Text('Sem movimentos neste extrato.')),
              if (payments.docs.isNotEmpty) const _Title('Pagamentos'),
              for (final payment in payments.docs) _PaymentTile(payment, statementId: id),
            ],
          ),
        ),
      ),
    );
  }
}

class _Amounts extends StatelessWidget {
  const _Amounts(this.bill);

  final CardBill bill;

  @override
  Widget build(BuildContext context) {
    final statement = bill.statement;
    // What other statements paid here, or received from here.
    final others = statement.totalCents - statement.paidCents - bill.due;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${PtFormat.date(statement.periodStart)} a ${PtFormat.date(statement.periodEnd)}'),
          Text('${FinanceStrings.statementStatus(bill.status)} · dia de pagamento ${PtFormat.date(bill.paymentDate)}'),
          const SizedBox(height: 12),
          _Row('Total', statement.totalCents),
          _Row('Pago', statement.paidCents),
          if (others.isPositive) _Row('Abatido com crédito de outros extratos', others),
          if (others.isNegative) _Row('Crédito para outros extratos', -others),
          const Divider(),
          _Row('Em dívida', bill.due, strong: true),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.amount, {this.strong = false});

  final String label;
  final Money amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? Theme.of(context).textTheme.titleMedium : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(PtFormat.money(amount), style: style),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// The part of a payment that went to this statement.
class _PaymentTile extends StatelessWidget {
  const _PaymentTile(this.payment, {required this.statementId});

  final Doc<FinanceTransaction> payment;
  final String statementId;

  @override
  Widget build(BuildContext context) {
    final tx = payment.value;
    final part = tx.statementPayments![statementId]!;
    return ListTile(
      leading: Icon(Icons.payments_outlined, color: Theme.of(context).colorScheme.primary),
      title: Row(
        children: [
          Flexible(child: Text(tx.description, overflow: TextOverflow.ellipsis)),
          if (payment.pending) const PendingIcon(),
        ],
      ),
      subtitle: Text(
        [
          PtFormat.date(tx.transactionDate),
          if (part != tx.amountCents) 'parte de ${PtFormat.money(tx.amountCents)}',
        ].join(' · '),
      ),
      trailing: Text(PtFormat.money(part), style: Theme.of(context).textTheme.titleMedium),
      onTap: () => context.push(Routes.transaction(payment.id)),
    );
  }
}
