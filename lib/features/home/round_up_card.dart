import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/widgets/private_text.dart';
import '../../application/doc.dart';
import 'home_section.dart';

/// Round Up of the month and everything it has put aside; nothing for who does not use it
/// (RF-FIN-37, 76).
class RoundUpCard extends ConsumerWidget {
  const RoundUpCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(todayProvider).yearMonth;
    final saved = ref.watch(summaryProvider(month)).value?.roundUpCents ?? Money.zero;
    final total = Money.sum([
      for (final portfolio in ref.watch(portfoliosProvider).value?.docs ?? const <Doc<FinancePortfolio>>[])
        if (portfolio.value.kind == FinancePortfolioKind.roundUp) portfolio.value.contributedCents ?? Money.zero,
    ]);
    final isUsed = (ref.watch(methodsProvider).value?.docs ?? const <Doc<FinancePaymentMethod>>[]).any(
      (method) => !method.value.archived && (method.value.roundUp?.enabled ?? false),
    );
    if (!isUsed && saved.isZero && total.isZero) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.titleMedium;
    return HomeSection(
      title: 'Round Up',
      children: [
        ListTile(
          title: const Text('Este mês'),
          trailing: PrivateText(PtFormat.money(saved), style: style),
          onTap: () => context.push(Routes.transactionList(month: month, hasRoundUp: true)),
        ),
        ListTile(
          title: const Text('Total acumulado'),
          trailing: PrivateText(PtFormat.money(total), style: style),
        ),
      ],
    );
  }
}
