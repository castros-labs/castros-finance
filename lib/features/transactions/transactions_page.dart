import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/new_transaction_button.dart';
import '../../app/widgets/transaction_tile.dart';
import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import 'transaction_filter.dart';

/// Transactions of one accounting month (RF-FIN-12…20, 28).
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key, this.query = const {}});

  /// Month and filters of `Routes.transactionList`; empty in the tab.
  final Map<String, String> query;

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  late var _month = switch (widget.query['mes']) {
    final month? => YearMonth.parse(month),
    null => today().yearMonth,
  };
  late var _filter = TransactionFilter.fromQuery(widget.query);
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    _search.clear();
    setState(() => _filter = const TransactionFilter());
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(ledgerSetupProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Movimentos')),
      floatingActionButton: const NewTransactionButton(),
      body: Column(
        children: [
          _MonthBar(month: _month, onChanged: (month) => setState(() => _month = month)),
          _MonthTotals(ref.watch(summaryProvider(_month)).value),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Pesquisar neste mês',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _filter.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Limpar pesquisa',
                        onPressed: () {
                          _search.clear();
                          setState(() => _filter = _filter.copyWith(text: ''));
                        },
                      ),
                isDense: true,
              ),
              onChanged: (text) => setState(() => _filter = _filter.copyWith(text: text)),
              // Otherwise the keyboard comes back every time a page over this one closes.
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            ),
          ),
          if (setup != null)
            Align(
              alignment: Alignment.centerLeft,
              child: FilterBar(filter: _filter, setup: setup, onChanged: (filter) => setState(() => _filter = filter)),
            ),
          Expanded(
            child: AsyncDocs(
              value: ref.watch(transactionsProvider(_month)),
              builder: (context, transactions) => _list(context, transactions, setup),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, DocList<FinanceTransaction> transactions, LedgerSetup? setup) {
    final shown = [
      for (final tx in transactions.docs)
        if (_filter.matches(tx.value, setup)) tx,
    ];
    if (shown.isEmpty) {
      return ListView(
        children: [
          InvalidNotice(transactions.invalid),
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              _filter.isActive ? 'Nenhum movimento com estes filtros.' : 'Sem movimentos neste mês.',
              textAlign: TextAlign.center,
            ),
          ),
          if (_filter.isActive)
            Center(
              child: TextButton(onPressed: _clear, child: const Text('Limpar filtros')),
            ),
        ],
      );
    }
    return ListView.builder(
      // Room for the button over the last amount.
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: shown.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return InvalidNotice(transactions.invalid);
        final tx = shown[index - 1];
        final date = tx.value.transactionDate;
        final startsDay = index == 1 || shown[index - 2].value.transactionDate != date;
        final tile = TransactionTile(tx, setup: setup);
        if (!startsDay) return tile;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(FinanceStrings.day(date), style: Theme.of(context).textTheme.titleSmall),
            ),
            tile,
          ],
        );
      },
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.month, required this.onChanged});

  final YearMonth month;
  final ValueChanged<YearMonth> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = today().yearMonth;
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Mês anterior',
          onPressed: () => onChanged(month.addMonths(-1)),
        ),
        Expanded(
          child: TextButton(
            onPressed: month == current ? null : () => onChanged(current),
            child: Text(FinanceStrings.month(month), style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Mês seguinte',
          onPressed: () => onChanged(month.addMonths(1)),
        ),
      ],
    );
  }
}

/// Totals of the month, read from its summary and never added up here (RF-FIN-14, 40).
class _MonthTotals extends StatelessWidget {
  const _MonthTotals(this.summary);

  final FinanceMonthSummary? summary;

  @override
  Widget build(BuildContext context) {
    final income = summary?.incomeCents ?? Money.zero;
    final expense = summary?.expenseCents ?? Money.zero;
    final activity = (summary?.activityInCents ?? Money.zero) - (summary?.activityOutCents ?? Money.zero);
    final hasActivity = summary != null && !(summary!.activityInCents.isZero && summary!.activityOutCents.isZero);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _Total('Rendimentos', income),
          _Total('Gastos', expense),
          hasActivity ? _Total('Atividades', activity) : _Total('Diferença', income - expense),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.amount);

  final String label;
  final Money amount;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        FittedBox(child: Text(PtFormat.money(amount), style: Theme.of(context).textTheme.titleMedium)),
      ],
    ),
  );
}
