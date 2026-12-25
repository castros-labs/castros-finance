import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import '../providers.dart';
import '../routes.dart';
import '../strings.dart';
import 'async_docs.dart';
import 'category_icons.dart';
import 'feedback.dart';
import 'private_text.dart';
import 'transaction_tile.dart';

typedef Confirmed = ({Doc<FinanceTransaction> saved, VoidCallback undo});

/// Confirms a pending transaction, as it is or as in [draft]. Null when it was refused.
Future<Confirmed?> confirmPending(
  BuildContext context,
  WidgetRef ref,
  Doc<FinanceTransaction> pending,
  LedgerSetup setup, {
  TransactionDraft? draft,
}) async {
  final ledger = ref.read(ledgerActionsProvider);
  final actions = ref.read(recurringActionsProvider);
  final recurring = ref.read(recurringProvider).value?.find(pending.value.recurringId);
  late final Doc<FinanceTransaction> saved;
  if (!await attempt(context, () async => saved = ledger.confirm(pending, setup, draft: draft))) return null;
  // The amount of this month is the suggestion for the next one.
  final last = recurring != null && recurring.value.variableAmount ? recurring.value.template.amountCents : null;
  final isNewAmount = last != null && last != saved.value.amountCents;
  if (isNewAmount) actions.rememberAmount(recurring!.id, saved.value.amountCents);
  return (
    saved: saved,
    undo: () {
      ledger.undoConfirm(saved, pending, setup);
      if (isNewAmount) actions.rememberAmount(recurring!.id, last);
    },
  );
}

void showConfirmed(BuildContext context, Confirmed confirmed, {VoidCallback? onUndo, bool hidesAmount = false}) {
  final tx = confirmed.saved.value;
  final text = [
    'Confirmado',
    tx.entityName ?? tx.description,
    if (!hidesAmount) signedAmount(tx),
    ?otherMonth(tx),
  ].join(' · ');
  showUndo(context, text, () {
    onUndo?.call();
    confirmed.undo();
  });
}

void skipPending(BuildContext context, WidgetRef ref, Doc<FinanceTransaction> pending, {VoidCallback? onUndo}) {
  final ledger = ref.read(ledgerActionsProvider);
  final skipped = ledger.skip(pending);
  showUndo(context, 'Mês saltado.', () {
    onUndo?.call();
    ledger.undoSkip(skipped);
  });
}

/// Pending transactions, oldest first, with "Confirmar" and "Saltar".
class PendingList extends ConsumerStatefulWidget {
  const PendingList({super.key, this.max, this.isPrivate = false});

  /// Shows only the first ones.
  final int? max;

  /// On the home screen, where the owner can hide the amounts.
  final bool isPrivate;

  @override
  ConsumerState<PendingList> createState() => _PendingListState();
}

class _PendingListState extends ConsumerState<PendingList> {
  /// Already answered: a second tap before the list changes would count twice.
  final _answered = <String>{};

  Future<void> _confirm(Doc<FinanceTransaction> pending, LedgerSetup setup) async {
    if (!_answered.add(pending.id)) return;
    final confirmed = await confirmPending(context, ref, pending, setup);
    if (confirmed == null) {
      _answered.remove(pending.id);
    } else if (mounted) {
      showConfirmed(
        context,
        confirmed,
        onUndo: () => _answered.remove(pending.id),
        hidesAmount: widget.isPrivate && ref.read(hideAmountsProvider),
      );
    }
  }

  void _skip(Doc<FinanceTransaction> pending) {
    if (_answered.add(pending.id)) skipPending(context, ref, pending, onUndo: () => _answered.remove(pending.id));
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(ledgerSetupProvider);
    final recurring = ref.watch(recurringProvider).value;
    final pending = ref.watch(pendingProvider).value;
    if (setup == null || recurring == null || pending == null) return const SizedBox.shrink();
    // Answered on this list, undone somewhere else.
    _answered.retainAll({for (final tx in pending) tx.id});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tx in pending.take(widget.max ?? pending.length))
          _PendingTile(
            tx,
            setup: setup,
            isPrivate: widget.isPrivate,
            // Without its template nobody knows: better one tap more than the wrong amount.
            isVariable: recurring.find(tx.value.recurringId)?.value.variableAmount ?? true,
            onConfirm: () => _confirm(tx, setup),
            onSkip: () => _skip(tx),
          ),
      ],
    );
  }
}

class _PendingTile extends StatelessWidget {
  const _PendingTile(
    this.pending, {
    required this.setup,
    required this.isPrivate,
    required this.isVariable,
    required this.onConfirm,
    required this.onSkip,
  });

  final Doc<FinanceTransaction> pending;
  final LedgerSetup setup;
  final bool isPrivate;
  final bool isVariable;
  final VoidCallback onConfirm;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final tx = pending.value;
    final theme = Theme.of(context);
    final category = setup.categories.find(tx.categoryId)?.value;
    final account = setup.accounts.find(tx.accountId)?.value.name ?? '—';
    final toAccount = setup.accounts.find(tx.toAccountId)?.value.name;
    final title = tx.entityName ?? tx.description;
    void open() => context.push(Routes.transaction(pending.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(
            category == null ? Icons.help_outline : categoryIcon(category.icon),
            color: theme.colorScheme.primary,
          ),
          title: Row(
            children: [
              Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
              if (pending.pending) const PendingIcon(),
            ],
          ),
          subtitle: Text(
            [
              PtFormat.date(tx.transactionDate),
              if (tx.description != title) tx.description,
              toAccount == null ? account : '$account → $toAccount',
              if (isVariable) 'confirme o valor',
            ].join(' · '),
          ),
          trailing: isPrivate
              ? PrivateText(signedAmount(tx), style: theme.textTheme.titleMedium)
              : Text(signedAmount(tx), style: theme.textTheme.titleMedium),
          onTap: open,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onSkip, child: const Text(FinanceStrings.skip)),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: isVariable ? open : onConfirm,
                child: Text(isVariable ? '${FinanceStrings.confirm}…' : FinanceStrings.confirm),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
