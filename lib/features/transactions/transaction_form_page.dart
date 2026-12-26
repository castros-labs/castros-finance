import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/account_sheet.dart';
import '../../app/widgets/feedback.dart';
import '../../app/widgets/pending_list.dart';
import '../../app/widgets/rule_sheet.dart';
import '../../app/widgets/transaction_fields.dart';
import '../../app/widgets/transaction_tile.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/bridge/bridge_rules.dart';
import '../../domain/ledger/statements.dart';
import '../../domain/ledger/transaction_rules.dart';
import 'receipt_tile.dart';

/// Quick add (RF-FIN-09): amount, merchant, Guardar. The same page shows a transaction to edit or
/// delete it (RF-FIN-12, 13, 15, 19, 20), and a pending one to confirm it (RF-FIN-18).
class TransactionFormPage extends ConsumerWidget {
  const TransactionFormPage({super.key, this.id, this.payCardId});

  final String? id;

  /// "Pagar cartão": starts as a transfer to this card, with the oldest debt (RF-FIN-30).
  final String? payCardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(ledgerSetupProvider);
    final settings = ref.watch(settingsProvider).value;
    if (setup == null || settings == null) return _page(const Center(child: CircularProgressIndicator()));
    if (id == null) {
      final payCard = setup.accounts.find(payCardId);
      final bills = ref.watch(cardBillsProvider)?[payCardId] ?? const <CardBill>[];
      return _TransactionForm(
        setup: setup,
        defaultMethodId: settings.value.defaultPaymentMethodId,
        payment: payCard == null
            ? null
            : (card: payCard, amount: bills.where((bill) => bill.due.isPositive).firstOrNull?.due),
      );
    }
    return AsyncDocs(
      value: ref.watch(transactionProvider(id!)),
      builder: (context, tx) {
        // Deleted here or on another device while the page was open.
        if (tx == null) return _page(const Center(child: Text('Este movimento já não existe.')));
        final isOpen = TransactionRules.isEditable(tx.value) && TransactionRules.recordable.contains(tx.value.type);
        if (!isOpen && !TransactionRules.isPending(tx.value)) {
          final isSkipped = tx.value.status == FinanceTransactionStatus.skipped;
          final isBridge = tx.value.bridgeEventId != null && tx.value.status == FinanceTransactionStatus.confirmed;
          return _page(
            ListView(
              children: [
                TransactionTile(tx, setup: setup),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    isSkipped
                        ? 'Este mês foi saltado: não conta para nada.'
                        : isBridge
                        ? 'Vem do ${FinanceStrings.tech}: o valor e a data corrigem-se lá.'
                        : 'Este movimento não se edita aqui.',
                  ),
                ),
                if (isBridge)
                  Center(
                    child: FilledButton.tonal(
                      onPressed: () => _changeAccount(context, ref, tx, setup),
                      child: const Text('Mudar conta'),
                    ),
                  ),
                if (isSkipped)
                  Center(
                    child: FilledButton.tonal(
                      onPressed: () => ref.read(ledgerActionsProvider).undoSkip(tx),
                      child: const Text('Voltar a pôr nos pendentes'),
                    ),
                  ),
              ],
            ),
          );
        }
        return _TransactionForm(key: ValueKey(id), initial: tx, setup: setup, defaultMethodId: null);
      },
    );
  }

  /// The only change of what came from castro's tech (RF-FIN-73).
  static Future<void> _changeAccount(
    BuildContext context,
    WidgetRef ref,
    Doc<FinanceTransaction> tx,
    LedgerSetup setup,
  ) async {
    final actions = ref.read(ledgerActionsProvider);
    final today = ref.read(todayProvider);
    final picked = await showAccountSheet(
      context,
      title: tx.value.type == FinanceTransactionType.income ? 'Em que conta entrou?' : 'De que conta saiu?',
      detail: '${tx.value.description} · ${signedAmount(tx.value)}',
      accounts: setup.accounts,
      action: 'Mudar conta',
      selected: tx.value.accountId,
      refusal: (account) => switch (BridgeRules.check(tx.value.transactionDate, account, today: today)) {
        null => null,
        final issue => FinanceStrings.ledgerIssue(issue),
      },
    );
    if (picked == null || picked.id == tx.value.accountId || !context.mounted) return;
    late final Doc<FinanceTransaction> moved;
    if (!await attempt(context, () async => moved = actions.changeAccount(tx, picked.id, setup))) return;
    if (!context.mounted) return;
    final name = setup.accounts.find(picked.id)?.value.name ?? '';
    showMessage(context, ['Conta mudada para $name', ?otherMonth(moved.value)].join(' · '));
  }

  static Widget _page(Widget body) => Scaffold(
    appBar: AppBar(title: const Text('Movimento')),
    body: body,
  );
}

/// "Guardar como regra?" after a category chosen by hand (RF-FIN-24). The transaction is stored
/// whatever the answer is.
Future<void> _offerRule(
  BuildContext context,
  TransactionInput input,
  FinanceTransaction tx,
  LedgerSetup setup, {
  FinanceTransaction? before,
}) async {
  final isCorrection = input.isPicked && tx.categoryId != null && tx.categoryId != before?.categoryId;
  final hasRule = input.suggestion.ruleId != null && input.suggestion.categoryId == tx.categoryId;
  if (!isCorrection || hasRule || tx.entityId == null) return;
  FocusScope.of(context).unfocus();
  await showRuleSheet(context, tx, setup);
}

class _TransactionForm extends ConsumerStatefulWidget {
  const _TransactionForm({super.key, this.initial, required this.setup, required this.defaultMethodId, this.payment});

  /// Always the latest version: its effects are the ones an edit reverses.
  final Doc<FinanceTransaction>? initial;
  final LedgerSetup setup;
  final String? defaultMethodId;

  /// What "Pagar cartão" fills in.
  final ({Doc<FinanceAccount> card, Money? amount})? payment;

  @override
  ConsumerState<_TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends ConsumerState<_TransactionForm> {
  final _fields = GlobalKey<TransactionFieldsState>();
  var _busy = false;

  /// Opened to be confirmed. It stays so while the page is open: the transaction changes before the
  /// question about the rule is answered.
  late final bool _isPending = widget.initial != null && TransactionRules.isPending(widget.initial!.value);

  late final String? _openedVersion = widget.initial?.value.version?.id;

  @override
  void initState() {
    super.initState();
    _openedVersion;
  }

  /// Another device changed it while it was open: the fields still show the old one, and saving them
  /// would undo that change.
  bool _isOutdated() {
    if (widget.initial?.value.version?.id == _openedVersion) return false;
    showMessage(context, FinanceStrings.changedWhileOpen);
    return true;
  }

  Future<void> _save() async {
    if (_busy || _isOutdated()) return;
    final input = await _fields.currentState!.submit();
    if (input == null || _busy || !mounted) return;
    final setup = widget.setup;
    final actions = ref.read(ledgerActionsProvider);
    final keeper = ref.read(receiptKeeperProvider);
    final uploads = ref.read(driveUploadsProvider);
    final before = widget.initial?.value;
    late final Doc<FinanceTransaction> saved;
    final accepted = await attempt(
      context,
      () async => saved = actions.save(input.draft, setup, before: widget.initial, hasReceipt: input.receipt != null),
    );
    if (!accepted || !mounted) return;
    _busy = true;
    final tx = saved.value;
    final receipt = input.receipt;
    final isKept = receipt == null || await keeper.attach(saved, receipt);
    if (!mounted) return;
    await _offerRule(context, input, tx, setup, before: before);
    if (!mounted) return;

    final category = setup.categories.find(tx.categoryId)?.value.name ?? FinanceStrings.uncategorized;
    final text = [
      'Guardado',
      if (before == null) ...[category, signedAmount(tx)],
      ?otherMonth(tx),
      if (!isKept) FinanceStrings.receiptNotKept,
    ].join(' · ');
    if (before == null) {
      showUndo(context, text, () {
        actions.delete(saved, setup);
        if (receipt != null) unawaited(keeper.forget(saved.id));
      });
    } else {
      showMessage(context, text);
    }
    context.pop();
    if (receipt != null) await uploads.askOnce();
  }

  Future<void> _confirm() async {
    if (_busy || _isOutdated()) return;
    final input = await _fields.currentState!.submit();
    if (input == null || _busy || !mounted) return;
    final setup = widget.setup;
    final pending = widget.initial!;
    final confirmed = await confirmPending(context, ref, pending, setup, draft: input.draft);
    if (confirmed == null || !mounted) return;
    _busy = true;
    await _offerRule(context, input, confirmed.saved.value, setup, before: pending.value);
    if (!mounted) return;
    showConfirmed(context, confirmed);
    context.pop();
  }

  Future<void> _skip() async {
    if (_busy || _isOutdated()) return;
    final skipped = await attempt(context, () async => skipPending(context, ref, widget.initial!));
    if (!skipped || !mounted) return;
    _busy = true;
    context.pop();
  }

  Future<void> _createRule() async {
    final created = await showRuleSheet(context, widget.initial!.value, widget.setup);
    if (created && mounted) showMessage(context, 'Regra guardada.');
  }

  Future<void> _delete() async {
    if (_busy) return;
    final tx = widget.initial!;
    final setup = widget.setup;
    final actions = ref.read(ledgerActionsProvider);
    late final Doc<FinanceTransaction> deleted;
    if (!await attempt(context, () async => deleted = actions.delete(tx, setup)) || !mounted) return;
    _busy = true;
    showUndo(context, 'Movimento eliminado.', () => actions.undoDelete(deleted, setup));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initial;
    final tx = initial?.value;
    final recurring = ref.watch(recurringProvider).value?.find(tx?.recurringId);
    // Of a variable one, the last amount: this month may have been created before it.
    final isVariable = _isPending && (recurring?.value.variableAmount ?? false);
    return FormScaffold(
      title: tx == null
          ? 'Novo movimento'
          : _isPending
          ? 'Por confirmar'
          : FinanceStrings.transactionType(tx.type),
      actions: [
        if (_isPending)
          TextButton(onPressed: _skip, child: const Text(FinanceStrings.skip))
        else if (tx != null) ...[
          IconButton(
            icon: const Icon(Icons.repeat),
            tooltip: recurring == null ? FinanceStrings.repeat : 'Ver o recorrente',
            onPressed: () => context.push(
              recurring == null ? Routes.repeatTransaction(initial!.id) : Routes.recurringItem(recurring.id),
            ),
          ),
          if (tx.type != FinanceTransactionType.transfer && tx.categoryId != null)
            IconButton(icon: const Icon(Icons.rule), tooltip: 'Criar regra', onPressed: _createRule),
          IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar movimento', onPressed: _delete),
        ],
      ],
      action: _isPending ? FinanceStrings.confirm : FinanceStrings.save,
      onAction: _isPending ? _confirm : _save,
      child: TransactionFields(
        key: _fields,
        initial: isVariable ? tx!.copyWith(amountCents: recurring!.value.template.amountCents) : tx,
        setup: widget.setup,
        defaultMethodId: widget.defaultMethodId,
        payment: widget.payment,
        changesAmount: isVariable,
        children: [if (initial != null && tx!.type != FinanceTransactionType.transfer) ReceiptTile(initial)],
      ),
    );
  }
}
