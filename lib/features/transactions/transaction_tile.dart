import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/category_icons.dart';
import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';

/// The sign says what happened to the account; a transfer between own accounts has none.
String signedAmount(FinanceTransaction tx) => switch (tx.type) {
  FinanceTransactionType.expense => PtFormat.money(-tx.amountCents),
  FinanceTransactionType.income => '+${PtFormat.money(tx.amountCents)}',
  FinanceTransactionType.transfer => PtFormat.money(tx.amountCents),
  FinanceTransactionType.investment || FinanceTransactionType.settlement =>
    tx.direction == FinanceDirection.incoming ? '+${PtFormat.money(tx.amountCents)}' : PtFormat.money(-tx.amountCents),
};

class TransactionTile extends StatelessWidget {
  const TransactionTile(this.transaction, {super.key, required this.setup});

  final Doc<FinanceTransaction> transaction;
  final LedgerSetup? setup;

  @override
  Widget build(BuildContext context) {
    final tx = transaction.value;
    final scheme = Theme.of(context).colorScheme;
    final category = setup?.categories.find(tx.categoryId)?.value;
    final account = setup?.accounts.find(tx.accountId)?.value.name ?? '—';
    final toAccount = setup?.accounts.find(tx.toAccountId)?.value.name ?? '—';
    final isTransfer = tx.type == FinanceTransactionType.transfer;
    final uncategorized = tx.categoryId == null;
    final roundUp = tx.roundUp?.cents ?? Money.zero;
    // The merchant is the title; the description only when it says something else.
    final title = tx.entityName ?? tx.description;
    final detail = [
      if (tx.description != title) tx.description,
      if (isTransfer)
        '$account → $toAccount'
      else ...[
        uncategorized
            ? FinanceStrings.uncategorized
            : '${category?.name ?? '—'}${tx.categorySource == FinanceCategorySource.history ? ' (sugerida)' : ''}',
        account,
      ],
      // A card purchase counts in the month its statement is paid (RF-FIN-28).
      if (tx.accountingMonth != tx.transactionDate.yearMonth) 'conta em ${FinanceStrings.month(tx.accountingMonth)}',
    ].join(' · ');
    return ListTile(
      leading: Icon(
        uncategorized ? Icons.help_outline : categoryIcon(category?.icon ?? ''),
        color: uncategorized ? scheme.error : scheme.primary,
      ),
      title: Row(
        children: [
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
          if (transaction.pending) const PendingIcon(),
        ],
      ),
      subtitle: Text(detail),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(signedAmount(tx), style: Theme.of(context).textTheme.titleMedium),
          if (roundUp.isPositive)
            Text('+${PtFormat.money(roundUp)} Round Up', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
      onTap: () => context.push(Routes.transaction(transaction.id)),
    );
  }
}
