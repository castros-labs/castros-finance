import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/date_field.dart';
import '../../app/widgets/feedback.dart';
import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/round_up.dart';
import '../../domain/ledger/transaction_rules.dart';
import 'transaction_tile.dart';

/// Records a transaction, or shows one to edit or delete it (RF-FIN-12, 13, 19, 20).
class TransactionFormPage extends ConsumerWidget {
  const TransactionFormPage({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(ledgerSetupProvider);
    final settings = ref.watch(settingsProvider).value;
    if (setup == null || settings == null) return _page(const Center(child: CircularProgressIndicator()));
    if (id == null) return _TransactionForm(setup: setup, defaultMethodId: settings.value.defaultPaymentMethodId);
    return AsyncDocs(
      value: ref.watch(transactionProvider(id!)),
      builder: (context, tx) {
        // Deleted here or on another device while the page was open.
        if (tx == null) return _page(const Center(child: Text('Este movimento já não existe.')));
        if (!TransactionRules.isEditable(tx.value)) {
          return _page(
            ListView(
              children: [
                TransactionTile(tx, setup: setup),
                const Padding(padding: EdgeInsets.all(16), child: Text('Este movimento não se edita aqui.')),
              ],
            ),
          );
        }
        return _TransactionForm(key: ValueKey(id), initial: tx, setup: setup, defaultMethodId: null);
      },
    );
  }

  static Widget _page(Widget body) => Scaffold(
    appBar: AppBar(title: const Text('Movimento')),
    body: body,
  );
}

class _TransactionForm extends ConsumerStatefulWidget {
  const _TransactionForm({super.key, this.initial, required this.setup, required this.defaultMethodId});

  /// Always the latest version: its effects are the ones an edit reverses.
  final Doc<FinanceTransaction>? initial;
  final LedgerSetup setup;
  final String? defaultMethodId;

  @override
  ConsumerState<_TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends ConsumerState<_TransactionForm> {
  final _form = GlobalKey<FormState>();

  FinanceTransaction? get _before => widget.initial?.value;

  late var _type = _before?.type ?? FinanceTransactionType.expense;
  late Money? _amount = _before?.amountCents;
  late var _date = _before?.transactionDate ?? today();
  late final _description = TextEditingController(text: _before?.description);
  late final _notes = TextEditingController(text: _before?.notes);
  late var _methodId = _before?.paymentMethodId ?? _firstMethod();
  late var _accountId = _before?.accountId ?? widget.setup.methods.find(_methodId)?.value.accountId;
  late var _toAccountId = _before?.toAccountId;
  late var _categoryId = _before?.categoryId;
  late var _skipRoundUp = _before?.roundUp?.skipped ?? false;
  var _busy = false;

  bool get _isExpense => _type == FinanceTransactionType.expense;
  bool get _isTransfer => _type == FinanceTransactionType.transfer;

  /// The default method, or the only one there is.
  String? _firstMethod() {
    final active = [
      for (final method in widget.setup.methods.docs)
        if (!method.value.archived) method.id,
    ];
    if (active.contains(widget.defaultMethodId)) return widget.defaultMethodId;
    return active.length == 1 ? active.single : null;
  }

  @override
  void dispose() {
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Active documents, plus the one already chosen even if it was archived since.
  Iterable<Doc<FinanceAccount>> _accounts(String? selected) => widget.setup.accounts.docs.where(
    (account) =>
        account.id == selected ||
        (!account.value.archived && (!_isTransfer || TransactionRules.allowsTransfer(account.value.type))),
  );

  /// Account that the transaction moves: an expense takes it from the method.
  Doc<FinanceAccount>? get _account => widget.setup.accounts.find(
    _isExpense
        ? (_methodId == _before?.paymentMethodId
              ? _before?.accountId ?? widget.setup.methods.find(_methodId)?.value.accountId
              : widget.setup.methods.find(_methodId)?.value.accountId)
        : _accountId,
  );

  void _changeType(FinanceTransactionType type) => setState(() {
    final wasSuggested = _description.text == FinanceStrings.withdrawal || _description.text == FinanceStrings.transfer;
    _type = type;
    _categoryId = null;
    if (_isTransfer && !_accounts(null).any((account) => account.id == _accountId)) _accountId = null;
    if (_isTransfer && _description.text.isEmpty) _description.text = FinanceStrings.transfer;
    if (!_isTransfer && wasSuggested) _description.clear();
  });

  /// "Levantamento": a transfer to cash (RF-FIN-13).
  void _withdrawal(String cashId) => setState(() {
    _toAccountId = cashId;
    if (_accountId == cashId) _accountId = null;
    if (_description.text.isEmpty || _description.text == FinanceStrings.transfer) {
      _description.text = FinanceStrings.withdrawal;
    }
  });

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    late final FinanceTransaction saved;
    final accepted = await attempt(
      context,
      () async => saved = ref
          .read(ledgerActionsProvider)
          .save(
            TransactionDraft(
              type: _type,
              amount: _amount!,
              date: _date,
              description: _description.text,
              methodId: _methodId,
              accountId: _accountId,
              toAccountId: _toAccountId,
              categoryId: _categoryId,
              skipRoundUp: _skipRoundUp,
              notes: _notes.text,
            ),
            widget.setup,
            before: widget.initial,
          ),
    );
    if (!accepted || !mounted) return;
    _busy = true;
    showMessage(
      context,
      saved.accountingMonth == saved.transactionDate.yearMonth
          ? 'Guardado.'
          : 'Guardado. Conta em ${FinanceStrings.month(saved.accountingMonth)}.',
    );
    context.pop();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final tx = widget.initial!;
    final setup = widget.setup;
    final actions = ref.read(ledgerActionsProvider);
    if (!await attempt(context, () async => actions.delete(tx, setup)) || !mounted) return;
    _busy = true;
    showUndo(context, 'Movimento eliminado.', () => actions.undoDelete(tx, setup));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final setup = widget.setup;
    final isNew = widget.initial == null;
    final cash = setup.accounts.docs
        .where((account) => !account.value.archived && account.value.type == FinanceAccountType.cash)
        .firstOrNull;
    final methods = setup.methods.docs.where(
      (method) => !method.value.archived || method.id == _before?.paymentMethodId,
    );
    final roundUp = _isExpense ? setup.methods.find(_methodId)?.value.roundUp : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? 'Novo movimento' : FinanceStrings.transactionType(_type)),
        actions: [
          if (!isNew)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar movimento', onPressed: _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (isNew) ...[
              SegmentedButton<FinanceTransactionType>(
                segments: [
                  for (final type in TransactionRules.recordable)
                    ButtonSegment(value: type, label: Text(FinanceStrings.transactionType(type))),
                ],
                selected: {_type},
                showSelectedIcon: false,
                onSelectionChanged: (types) => _changeType(types.single),
              ),
              const SizedBox(height: 16),
            ],
            EuroField(
              label: 'Valor',
              autofocus: isNew,
              initialValue: _amount,
              validator: (value) => value.isZero ? 'O valor tem de ser maior do que zero.' : null,
              onChanged: (value) => setState(() => _amount = value),
            ),
            const SizedBox(height: 16),
            if (_isTransfer && cash != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.local_atm),
                  label: const Text(FinanceStrings.withdrawal),
                  onPressed: () => _withdrawal(cash.id),
                ),
              ),
              const SizedBox(height: 8),
            ],
            TextFormField(
              controller: _description,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Descrição', counterText: ''),
              validator: (text) => (text ?? '').trim().isEmpty ? FinanceStrings.required : null,
            ),
            const SizedBox(height: 16),
            if (_isExpense)
              _Choice(
                // A new key when the options change, or the field would keep its old value.
                key: const ValueKey('method'),
                label: 'Pago com',
                value: _methodId,
                options: {for (final method in methods) method.id: method.value.name},
                emptyHint: 'Crie primeiro um método de pagamento.',
                onEmpty: () => context.push(Routes.newMethod),
                onChanged: (id) => setState(() => _methodId = id),
              )
            else
              _Choice(
                key: ValueKey('from-$_type-$_accountId'),
                label: _isTransfer ? 'Da conta' : 'Conta',
                value: _accountId,
                options: {for (final account in _accounts(_before?.accountId)) account.id: account.value.name},
                emptyHint: 'Crie primeiro uma conta.',
                onEmpty: () => context.push(Routes.newAccount),
                onChanged: (id) => setState(() => _accountId = id),
              ),
            const SizedBox(height: 16),
            if (_isTransfer)
              _Choice(
                key: ValueKey('to-$_toAccountId'),
                label: 'Para a conta',
                value: _toAccountId,
                options: {for (final account in _accounts(_before?.toAccountId)) account.id: account.value.name},
                emptyHint: 'Crie primeiro outra conta.',
                onEmpty: () => context.push(Routes.newAccount),
                onChanged: (id) => setState(() => _toAccountId = id),
              )
            else
              DropdownButtonFormField<String?>(
                key: ValueKey('category-$_type'),
                initialValue: _categoryId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoria'),
                items: [
                  const DropdownMenuItem(child: Text('Por categorizar')),
                  for (final category in setup.categories.docs)
                    if (category.id == _before?.categoryId ||
                        (!category.value.archived && TransactionRules.allowsCategory(_type, category.value.kind)))
                      DropdownMenuItem(value: category.id, child: Text(category.value.name)),
                ],
                onChanged: (id) => _categoryId = id,
              ),
            const SizedBox(height: 8),
            DateField(label: 'Data', value: _date, onChanged: (date) => setState(() => _date = date)),
            ..._cardMonth(context),
            if (roundUp != null && roundUp.enabled) ..._roundUp(roundUp),
            TextFormField(
              controller: _notes,
              maxLength: 1000,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notas (opcional)', counterText: ''),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text(FinanceStrings.save)),
          ],
        ),
      ),
    );
  }

  /// Month in which a card transaction counts, before saving it (RF-FIN-28).
  List<Widget> _cardMonth(BuildContext context) {
    final account = _account;
    final card = account?.value.creditCard;
    if (account == null || card == null) return const [];
    // Saved and not moved: the stored month, whatever the terms of the card are now.
    final before = _before;
    final kept = before != null && before.transactionDate == _date && before.accountId == account.id;
    final statement = CardStatement.of(_date, card);
    final month = kept ? before.accountingMonth : statement.accountingMonth;
    return [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.credit_card),
        title: Text('Conta em ${FinanceStrings.month(month)}'),
        subtitle: kept ? null : Text('Extrato de ${PtFormat.date(statement.start)} a ${PtFormat.date(statement.end)}'),
      ),
    ];
  }

  List<Widget> _roundUp(FinanceRoundUp terms) {
    final amount = _amount;
    // Nothing changed that decides it: what was applied stays, as in LedgerActions.
    final before = _before;
    final kept =
        before != null &&
        before.paymentMethodId == _methodId &&
        before.amountCents == amount &&
        (before.roundUp?.skipped ?? false) == _skipRoundUp;
    final roundUp = kept
        ? before.roundUp?.cents ?? Money.zero
        : amount == null
        ? Money.zero
        : roundUpOf(amount, _type, terms, skipped: _skipRoundUp);
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Sem Round Up'),
        subtitle: Text(
          roundUp.isZero
              ? 'Nada a arredondar.'
              : 'Round Up de ${PtFormat.money(roundUp)}: saem ${PtFormat.money(amount! + roundUp)} da conta.',
        ),
        value: _skipRoundUp,
        onChanged: (skip) => setState(() => _skipRoundUp = skip),
      ),
      const SizedBox(height: 8),
    ];
  }
}

/// Required choice. With no options, it leads to where they are created.
class _Choice extends StatelessWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.emptyHint,
    required this.onEmpty,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final Map<String, String> options;
  final String emptyHint;
  final VoidCallback onEmpty;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.add_circle_outline),
        title: Text(emptyHint),
        onTap: onEmpty,
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: options.containsKey(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final MapEntry(key: id, value: name) in options.entries) DropdownMenuItem(value: id, child: Text(name)),
      ],
      validator: (id) => id == null ? FinanceStrings.required : null,
      onChanged: onChanged,
    );
  }
}
