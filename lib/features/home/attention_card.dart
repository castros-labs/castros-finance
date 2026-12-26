import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/pending_list.dart';
import '../../app/widgets/private_text.dart';
import '../../domain/home/attention.dart';
import '../../domain/ledger/statements.dart';
import 'home_section.dart';

/// What needs the owner, most urgent first (RF-FIN-76, RF-HUB-42).
class AttentionCard extends ConsumerWidget {
  const AttentionCard({super.key});

  /// Longer lists have a page of their own: the balances stay on the first screen.
  static const _max = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final pending = ref.watch(pendingProvider).value;
    final cards = ref.watch(activeCardsProvider);
    final upcoming = ref.watch(upcomingProvider);
    final isLoading =
        settings == null ||
        pending == null ||
        cards == null ||
        upcoming == null ||
        ref.watch(ledgerSetupProvider) == null;
    if (isLoading) {
      return const HomeSection(
        title: 'Atenção',
        children: [Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: LinearProgressIndicator())],
      );
    }

    final uploads = ref.watch(uploadsProvider).value ?? const [];
    final unauthorized = uploads.where((item) => item.issue == UploadIssue.authorization).length;
    final failed = uploads.where((item) => item.state == UploadState.failed).length;
    // One line for all of them, whatever the number: the balances stay on the first screen.
    final bridge = ref.watch(bridgeEventsProvider).value?.docs.length ?? 0;
    final toReview = ref.watch(recurringToReviewProvider).length;
    final scheme = Theme.of(context).colorScheme;
    final today = ref.watch(todayProvider);
    final tiles = [
      if (settings.value.onboardingCompletedAt == null)
        ListTile(
          leading: const Icon(Icons.checklist),
          title: const Text('Continuar configuração'),
          subtitle: const Text('Contas, cartões, métodos de pagamento e categorias'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.onboarding),
        ),
      if (toReview > 0)
        ListTile(
          leading: Icon(Icons.warning_amber, color: scheme.error),
          title: Text(toReview == 1 ? '1 recorrente por rever' : '$toReview recorrentes por rever'),
          subtitle: const Text('Usa algo que foi arquivado ou apagado.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.recurring),
        ),
      if (unauthorized > 0)
        ListTile(
          leading: Icon(Icons.cloud_off_outlined, color: scheme.error),
          title: const Text(FinanceStrings.authorizeDrive),
          subtitle: Text(unauthorized == 1 ? '1 fatura à espera' : '$unauthorized faturas à espera'),
          onTap: () async {
            final isAuthorized = await ref.read(driveUploadsProvider).authorize();
            if (!isAuthorized && context.mounted) showMessage(context, 'O Google Drive não ficou autorizado.');
          },
        ),
      if (failed > 0)
        ListTile(
          leading: Icon(Icons.sync_problem, color: scheme.error),
          title: Text(failed == 1 ? '1 fatura não foi enviada' : '$failed faturas não foram enviadas'),
          subtitle: const Text('Repetir ou descartar'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.uploads),
        ),
      for (final card in cards)
        if ([...card.bills.where((bill) => bill.isToPay)] case final bills when bills.isNotEmpty)
          _billsTile(context, card, bills, today: today),
      if (bridge > 0)
        ListTile(
          leading: Icon(Icons.build_outlined, color: scheme.primary),
          title: Text(FinanceStrings.bridgePending(bridge)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.pending),
        ),
      if (pending.isNotEmpty) const PendingList(max: _max, isPrivate: true),
      if (pending.length > _max) _more(context, 'Ver todos (${pending.length})', Routes.pending),
    ];
    return HomeSection(
      title: 'Atenção',
      children: [
        ...tiles,
        if (tiles.isEmpty && upcoming.isEmpty)
          ListTile(
            leading: Icon(Icons.check_circle_outline, color: scheme.primary),
            title: const Text('Nada pendente'),
          ),
        if (upcoming.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Próximos ${Attention.days} dias', style: Theme.of(context).textTheme.titleSmall),
          ),
          for (final item in upcoming.take(_max)) _upcomingTile(context, item),
          if (upcoming.length > _max) _more(context, 'e mais ${upcoming.length - _max}', Routes.recurring),
        ],
      ],
    );
  }

  /// A closed statement stays here until it is paid (RF-FIN-33). One line per card, so that several
  /// statements do not push the balances off the screen.
  Widget _billsTile(BuildContext context, CardBills card, List<CardBill> bills, {required LisbonDate today}) {
    final scheme = Theme.of(context).colorScheme;
    final oldest = bills.map((bill) => bill.paymentDate).reduce((a, b) => b.isBefore(a) ? b : a);
    final date = PtFormat.date(oldest);
    final when = oldest.isBefore(today) ? 'Por pagar desde $date' : 'A pagar a $date';
    return ListTile(
      leading: Icon(Icons.credit_card, color: scheme.error),
      title: Text(bills.length == 1 ? 'Extrato ${card.name}' : '${bills.length} extratos ${card.name}'),
      subtitle: Text(when),
      trailing: PrivateText(
        PtFormat.money(Money.sum(bills.map((bill) => bill.due))),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.error),
      ),
      onTap: () => context.push(Routes.card(card.accountId)),
    );
  }

  Widget _upcomingTile(BuildContext context, Upcoming item) => ListTile(
    dense: true,
    leading: Icon(item.kind == UpcomingKind.cardPayment ? Icons.credit_card : Icons.repeat),
    title: Text(item.name),
    subtitle: Text(FinanceStrings.day(item.date)),
    trailing: item.amount == null
        ? const Text('valor varia')
        : PrivateText(PtFormat.money(item.amount!), style: Theme.of(context).textTheme.bodyMedium),
    onTap: () =>
        context.push(item.kind == UpcomingKind.cardPayment ? Routes.card(item.id) : Routes.recurringItem(item.id)),
  );

  Widget _more(BuildContext context, String label, String route) => Align(
    alignment: Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: TextButton(onPressed: () => context.push(route), child: Text(label)),
    ),
  );
}
