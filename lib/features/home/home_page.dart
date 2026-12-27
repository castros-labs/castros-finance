import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/new_transaction_button.dart';
import '../../domain/home/home_card.dart';
import 'attention_card.dart';
import 'balances_card.dart';
import 'month_card.dart';
import 'round_up_card.dart';

/// "Hoje" of the Finance app (RF-FIN-38, 76). It never reads the transactions of the month.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isHidden = ref.watch(hideAmountsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text("castro's finance"),
        actions: [
          PrivacyButton(isHidden: isHidden, onPressed: ref.read(hideAmountsProvider.notifier).toggle),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: FinanceStrings.customizeHome,
            onPressed: () => context.push(Routes.customizeHome),
          ),
        ],
      ),
      floatingActionButton: const NewTransactionButton(),
      body: AsyncDocs<DocList<FinanceAccount>>(
        value: ref.watch(accountsProvider),
        builder: (context, accounts) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            InvalidNotice(accounts.invalid),
            const AttentionCard(),
            for (final (:card, :visible) in ref.watch(homeLayoutProvider))
              if (visible)
                switch (card) {
                  HomeCard.balances => BalancesCard(accounts, month: ref.watch(todayProvider).yearMonth),
                  HomeCard.month => const MonthCard(),
                  HomeCard.roundUp => const RoundUpCard(),
                },
            LastSyncText(ref.watch(lastSyncProvider)),
          ],
        ),
      ),
    );
  }
}
