import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/bridge/bridge_actions.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/bridge/bridge_rules.dart';
import '../../domain/ledger/transaction_rules.dart';
import '../providers.dart';
import '../strings.dart';
import 'account_sheet.dart';
import 'feedback.dart';
import 'transaction_tile.dart';

/// Money of the repairs waiting to be confirmed or ignored, oldest first (RF-FIN-72).
class BridgeList extends ConsumerStatefulWidget {
  const BridgeList({super.key});

  @override
  ConsumerState<BridgeList> createState() => _BridgeListState();
}

class _BridgeListState extends ConsumerState<BridgeList> {
  /// Being answered, or answered and still on the list.
  final _answered = <String>{};

  Future<void> _answer(BridgeEvent event, Future<String> Function() answer) async {
    if (_answered.contains(event.eventId)) return;
    setState(() => _answered.add(event.eventId));
    late final String done;
    final accepted = await attempt(context, () async => done = await answer());
    if (!mounted) return;
    if (accepted) {
      showMessage(context, done);
    } else {
      setState(() => _answered.remove(event.eventId));
    }
  }

  Future<void> _confirm(BridgeItem item, LedgerSetup setup, String accountId, {bool remember = false}) =>
      _answer(item.event, () async {
        final tx = await ref.read(bridgeActionsProvider).confirm(item.event, accountId, setup, remember: remember);
        final account = setup.accounts.find(tx.accountId)?.value.name;
        return ['Confirmado', tx.description, signedAmount(tx), ?account, ?otherMonth(tx)].join(' · ');
      });

  Future<void> _choose(BridgeItem item, LedgerSetup setup, {required bool isMapped}) async {
    final event = item.event;
    final today = ref.read(todayProvider);
    final picked = await showAccountSheet(
      context,
      title: event.direction == BridgeEventDirection.moneyIn ? 'Em que conta entrou?' : 'De que conta saiu?',
      detail:
          '${event.description} · ${_amountOf(event)}\n'
          'Origem no castro\'s tech: ${FinanceStrings.fundingKey(event.fundingKey)}',
      accounts: setup.accounts,
      action: FinanceStrings.confirm,
      selected: item.accountId,
      // Another account for one that has its own is an exception, unless the owner says otherwise.
      remember: !isMapped,
      refusal: (account) => _refusalOf(BridgeRules.check(event.occurredOn, account, today: today)),
    );
    if (picked != null && mounted) await _confirm(item, setup, picked.id, remember: picked.remember);
  }

  Future<void> _dismiss(BridgeEvent event) async {
    final sure = await confirm(
      context,
      title: 'Ignorar este movimento?',
      body:
          '${event.description} · ${_amountOf(event)}\n\n'
          'Use só para o que já registou à mão. O saldo não muda e não é possível voltar atrás.',
      action: FinanceStrings.dismiss,
    );
    if (!sure || !mounted) return;
    await _answer(event, () async {
      await ref.read(bridgeActionsProvider).dismiss(event);
      return 'Ignorado · ${event.description}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(ledgerSetupProvider);
    final items = ref.watch(bridgeInboxProvider);
    if (setup == null || items == null) return const SizedBox.shrink();
    _answered.retainAll({for (final item in items) item.event.eventId});
    final isOnline = ref.watch(isOnlineProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isOnline)
          const ListTile(
            leading: Icon(Icons.cloud_off_outlined),
            title: Text('Sem ligação'),
            subtitle: Text('Estes movimentos confirmam-se só com rede, para nunca contarem duas vezes.'),
          ),
        for (final item in items)
          _BridgeTile(
            key: ValueKey(item.event.eventId),
            item,
            account: setup.accounts.find(item.accountId)?.value,
            isBusy: _answered.contains(item.event.eventId),
            isOnline: isOnline,
            onConfirm: item.accountId == null ? null : () => _confirm(item, setup, item.accountId!),
            onChoose: item.isAccountFixed ? null : () => _choose(item, setup, isMapped: item.accountId != null),
            onDismiss: () => _dismiss(item.event),
          ),
      ],
    );
  }
}

String _amountOf(BridgeEvent event) => event.direction == BridgeEventDirection.moneyIn
    ? '+${PtFormat.money(event.amountCents)}'
    : PtFormat.money(-event.amountCents);

String? _refusalOf(LedgerIssue? issue) => switch (issue) {
  null => null,
  LedgerIssue.dateBeforeOpening => FinanceStrings.bridgeBeforeOpening,
  _ => FinanceStrings.ledgerIssue(issue),
};

class _BridgeTile extends StatelessWidget {
  const _BridgeTile(
    this.item, {
    super.key,
    required this.account,
    required this.isBusy,
    required this.isOnline,
    required this.onConfirm,
    required this.onChoose,
    required this.onDismiss,
  });

  final BridgeItem item;
  final FinanceAccount? account;
  final bool isBusy;
  final bool isOnline;

  /// In the account shown. Null when there is none.
  final VoidCallback? onConfirm;

  /// In another account. Null for a reversal, which has no choice.
  final VoidCallback? onChoose;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final event = item.event;
    final theme = Theme.of(context);
    final canAnswer = isOnline && !isBusy && item.isReady;
    final needsChoice = item.accountId == null || (item.issue != null && onChoose != null);
    final notes = [
      if (item.reversesIgnored)
        'O movimento que este estorno anula foi ignorado. Se não o registou à mão, ignore também este.',
      ?_refusalOf(item.issue),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(Icons.build_outlined, color: theme.colorScheme.primary),
          title: Text(event.description),
          // The notes stay with their event for a screen reader too.
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  PtFormat.date(event.occurredOn),
                  account?.name ?? '${FinanceStrings.fundingKey(event.fundingKey)}: escolha a conta',
                ].join(' · '),
              ),
              for (final note in notes) Text(note, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ),
          trailing: Text(_amountOf(event), style: theme.textTheme.titleMedium),
          onTap: canAnswer ? onChoose : null,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              TextButton(onPressed: canAnswer ? onDismiss : null, child: const Text(FinanceStrings.dismiss)),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: !canAnswer
                    ? null
                    : needsChoice
                    ? onChoose
                    : item.issue == null
                    ? onConfirm
                    : null,
                child: Text(needsChoice ? '${FinanceStrings.confirm}…' : FinanceStrings.confirm),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
