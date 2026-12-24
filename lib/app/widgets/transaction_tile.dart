import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../strings.dart';
import 'async_docs.dart';
import 'category_icons.dart';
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

/// `conta em janeiro de 2027`, when a card purchase counts in another month (RF-FIN-28).
String? otherMonth(FinanceTransaction tx) =>
    tx.accountingMonth == tx.transactionDate.yearMonth ? null : 'conta em ${FinanceStrings.month(tx.accountingMonth)}';

class TransactionTile extends StatelessWidget {
  const TransactionTile(this.transaction, {super.key, required this.setup, this.showsDate = false});

  final Doc<FinanceTransaction> transaction;
  final LedgerSetup? setup;

  /// For a list that is not divided by days.
  final bool showsDate;

  @override
  Widget build(BuildContext context) {
    final tx = transaction.value;
    final scheme = Theme.of(context).colorScheme;
    final category = setup?.categories.find(tx.categoryId)?.value;
    final account = setup?.accounts.find(tx.accountId)?.value.name ?? '—';
    final toAccount = setup?.accounts.find(tx.toAccountId)?.value.name ?? '—';
    final isTransfer = tx.type == FinanceTransactionType.transfer;
    final isSettlement = tx.type == FinanceTransactionType.settlement;
    final uncategorized = tx.categoryId == null;
    final roundUp = tx.roundUp?.cents ?? Money.zero;
    // The merchant is the title; the description only when it says something else.
    final title = tx.entityName ?? tx.description;
    final person = setup?.thirdParties.find(tx.thirdParty?.thirdPartyId)?.value.name;
    final detail = [
      if (showsDate) PtFormat.date(tx.transactionDate),
      if (tx.status == FinanceTransactionStatus.pending) 'por confirmar',
      if (tx.status == FinanceTransactionStatus.skipped) 'saltado',
      if (tx.description != title) tx.description,
      if (isTransfer)
        '$account → $toAccount'
      else ...[
        uncategorized
            ? FinanceStrings.uncategorized
            : '${category?.name ?? '—'}${tx.categorySource == FinanceCategorySource.history ? ' (sugerida)' : ''}',
        account,
      ],
      ?otherMonth(tx),
      if (tx.thirdParty case final party? when !isSettlement)
        '${person ?? '—'}: ${PtFormat.money(party.shareCents)}'
      // The description keeps the name the person had then.
      else if (person != null && !title.contains(person))
        person,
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
      onTap: () => context.push(isSettlement ? Routes.settlement(transaction.id) : Routes.transaction(transaction.id)),
    );
  }
}
