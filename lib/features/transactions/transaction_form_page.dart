import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/category_icons.dart';
import '../../app/widgets/date_field.dart';
import '../../app/widgets/feedback.dart';
import '../../app/widgets/rule_sheet.dart';
import '../../app/widgets/transaction_tile.dart';
import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/categorization/categorize.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/round_up.dart';
import '../../domain/ledger/statements.dart';
import '../../domain/ledger/third_party_share.dart';
import '../../domain/ledger/transaction_rules.dart';
import 'category_picker.dart';
import 'entity_field.dart';
import 'third_party_field.dart';

/// Quick add (RF-FIN-09): amount, merchant, Guardar. The same page shows a transaction to edit or
/// delete it (RF-FIN-12, 13, 15, 19, 20).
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
        if (!TransactionRules.isEditable(tx.value) || !TransactionRules.recordable.contains(tx.value.type)) {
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
  final _form = GlobalKey<FormState>();

  FinanceTransaction? get _before => widget.initial?.value;

  late var _type =
      _before?.type ?? (widget.payment == null ? FinanceTransactionType.expense : FinanceTransactionType.transfer);
  late Money? _amount = _before?.amountCents ?? widget.payment?.amount;
  late var _date = _before?.transactionDate ?? today();
  late final _entity = TextEditingController(text: _before?.entityName);

  /// Empty while it is just the name of the merchant, so changing one changes both.
  late final _description = TextEditingController(
    text: widget.payment != null
        ? FinanceStrings.cardPayment
        : _before?.description == _before?.entityName
        ? null
        : _before?.description,
  );
  late final _notes = TextEditingController(text: _before?.notes);
  late var _methodId = _before?.paymentMethodId ?? _firstMethod();
  late var _accountId = widget.payment != null
      ? widget.payment!.card.value.creditCard?.paymentAccountId
      : _before?.accountId ?? widget.setup.methods.find(_methodId)?.value.accountId;
  late var _toAccountId = _before?.toAccountId ?? widget.payment?.card.id;

  /// Chosen by hand: from then on the engine does not change it.
  Categorization? _picked;
  late var _share = ShareChoice.of(_before?.thirdParty);
  late var _skipRoundUp = _before?.roundUp?.skipped ?? false;
  late var _details = _before != null;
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
    _entity.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Active documents, plus the one already chosen even if it was archived since. A transfer goes to
  /// a card, never out of it.
  Iterable<Doc<FinanceAccount>> _accounts(String? selected, {bool isDestination = false}) =>
      widget.setup.accounts.docs.where(
        (account) =>
            account.id == selected ||
            (!account.value.archived &&
                (!_isTransfer || isDestination || TransactionRules.allowsTransferFrom(account.value.type))),
      );

  /// Account that the transaction moves: an expense takes it from the method.
  Doc<FinanceAccount>? get _account => widget.setup.accounts.find(
    _isExpense
        ? (_methodId == _before?.paymentMethodId
              ? _before?.accountId ?? widget.setup.methods.find(_methodId)?.value.accountId
              : widget.setup.methods.find(_methodId)?.value.accountId)
        : _accountId,
  );

  /// Known entity with the name in the field. One nobody touched is the one of the transaction.
  Doc<FinanceEntity>? get _knownEntity {
    final before = _before;
    final untouched = before?.entityId != null && before!.entityName == _entity.text;
    return untouched
        ? widget.setup.entities.find(before.entityId)
        : LedgerActions.findEntity(widget.setup, _entity.text);
  }

  Categorization _suggestion() {
    final entity = _knownEntity;
    return suggestCategory(
      type: _type,
      description: _description.text,
      entityName: _entity.text,
      rules: {for (final rule in widget.setup.rules.docs) rule.id: rule.value},
      categoryKinds: {
        for (final category in widget.setup.categories.docs)
          if (!category.value.archived) category.id: category.value.kind,
      },
      entityId: entity?.id,
      entityStats: entity?.value.categoryStats ?? const {},
    );
  }

  /// By hand, or as it was stored; the engine only fills what has no category.
  Categorization _category(Categorization suggestion) {
    if (_picked case final picked?) return picked;
    final before = _before;
    if (before?.categoryId == null) return suggestion;
    return (categoryId: before!.categoryId, source: before.categorySource, ruleId: null);
  }

  Future<void> _pickCategory(String? current) async {
    FocusScope.of(context).unfocus();
    final choice = await pickCategory(context, widget.setup, _type, current);
    if (choice == null || !mounted) return;
    setState(
      () => _picked = choice.id == null
          ? uncategorized
          : (categoryId: choice.id, source: FinanceCategorySource.manual, ruleId: null),
    );
  }

  static const _suggestedDescriptions = {
    FinanceStrings.transfer,
    FinanceStrings.withdrawal,
    FinanceStrings.cardPayment,
  };

  void _changeDestination(String? id) => setState(() {
    _toAccountId = id;
    if (_description.text.isEmpty || _suggestedDescriptions.contains(_description.text)) {
      final isCard = widget.setup.accounts.find(id)?.value.creditCard != null;
      _description.text = isCard ? FinanceStrings.cardPayment : FinanceStrings.transfer;
    }
  });

  void _changeType(FinanceTransactionType type) => setState(() {
    final wasSuggested = _suggestedDescriptions.contains(_description.text);
    _type = type;
    _picked = null;
    if (_isTransfer && !_accounts(null).any((account) => account.id == _accountId)) _accountId = null;
    if (_isTransfer && _description.text.isEmpty) _description.text = FinanceStrings.transfer;
    if (!_isTransfer && wasSuggested) _description.clear();
  });

  /// "Levantamento": a transfer to cash (RF-FIN-13).
  void _withdrawal(String cashId) => setState(() {
    _toAccountId = cashId;
    if (_accountId == cashId) _accountId = null;
    if (_description.text.isEmpty || _suggestedDescriptions.contains(_description.text)) {
      _description.text = FinanceStrings.withdrawal;
    }
  });

  Future<void> _save() async {
    if (_busy) return;
    final wrong = _form.currentState!.validateGranularly();
    if (wrong.isNotEmpty) {
      // The form is longer than the screen: the first error has to be seen.
      await Scrollable.ensureVisible(wrong.first.context, alignment: 0.3);
      return;
    }
    final setup = widget.setup;
    final actions = ref.read(ledgerActionsProvider);
    final before = _before;
    final suggestion = _suggestion();
    late final Doc<FinanceTransaction> saved;
    final accepted = await attempt(
      context,
      () async => saved = actions.save(
        TransactionDraft(
          type: _type,
          amount: _amount!,
          date: _date,
          description: _description.text,
          entityName: _entity.text,
          methodId: _methodId,
          accountId: _accountId,
          toAccountId: _toAccountId,
          category: _category(suggestion),
          skipRoundUp: _skipRoundUp,
          thirdParty: _share.part,
          notes: _notes.text,
        ),
        setup,
        before: widget.initial,
      ),
    );
    if (!accepted || !mounted) return;
    _busy = true;
    final tx = saved.value;

    // The transaction is stored whatever the answer is (RF-FIN-24).
    final isCorrection = _picked != null && tx.categoryId != null && tx.categoryId != before?.categoryId;
    final hasRule = suggestion.ruleId != null && suggestion.categoryId == tx.categoryId;
    if (isCorrection && !hasRule && tx.entityId != null) {
      FocusScope.of(context).unfocus();
      await showRuleSheet(context, tx, setup);
      if (!mounted) return;
    }

    final category = setup.categories.find(tx.categoryId)?.value.name ?? FinanceStrings.uncategorized;
    final text = [
      'Guardado',
      if (before == null) ...[category, signedAmount(tx)],
      if (tx.accountingMonth != tx.transactionDate.yearMonth) 'conta em ${FinanceStrings.month(tx.accountingMonth)}',
    ].join(' · ');
    if (before == null) {
      showUndo(context, text, () => actions.delete(saved, setup));
    } else {
      showMessage(context, text);
    }
    context.pop();
  }

  Future<void> _createRule() async {
    final created = await showRuleSheet(context, _before!, widget.setup);
    if (created && mounted) showMessage(context, 'Regra guardada.');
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
    final category = _category(_suggestion());
    // Nothing required stays hidden.
    final isShareWrong = _share.thirdPartyId != null && _shareOf(_share.part) == null;
    final isIncomplete =
        _isTransfer || isShareWrong || (_isExpense ? setup.methods.find(_methodId) == null : _accountId == null);
    final showDetails = _details || isIncomplete;
    final roundUp = _isExpense ? setup.methods.find(_methodId)?.value.roundUp : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? 'Novo movimento' : FinanceStrings.transactionType(_type)),
        actions: [
          if (!isNew) ...[
            if (!_isTransfer && _before?.categoryId != null)
              IconButton(icon: const Icon(Icons.rule), tooltip: 'Criar regra', onPressed: _createRule),
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar movimento', onPressed: _delete),
          ],
        ],
      ),
      body: Form(
        key: _form,
        child: Column(
          children: [
            Expanded(
              // Not a lazy list: a field out of sight still has to be validated.
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    if (!_isTransfer) ...[
                      EntityField(
                        controller: _entity,
                        entities: setup.entities.docs,
                        isKnown:
                            _knownEntity != null || (_entity.text.isNotEmpty && _entity.text == _before?.entityName),
                        onChanged: () => setState(() {}),
                        validator: (text) => (text ?? '').trim().isEmpty && _description.text.trim().isEmpty
                            ? FinanceStrings.merchantOrDescription
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Align(alignment: Alignment.centerLeft, child: _categoryChip(context, category)),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mais detalhes'),
                        subtitle: showDetails ? null : Text(_summary()),
                        trailing: isIncomplete ? null : Icon(showDetails ? Icons.expand_less : Icons.expand_more),
                        onTap: isIncomplete ? null : () => setState(() => _details = !_details),
                      ),
                    ],
                    if (showDetails) ...[
                      TextFormField(
                        controller: _description,
                        maxLength: 120,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: _isTransfer ? 'Descrição' : 'Descrição (opcional com comerciante)',
                          counterText: '',
                        ),
                        validator: (text) =>
                            _isTransfer && (text ?? '').trim().isEmpty ? FinanceStrings.required : null,
                        // The engine reads it.
                        onChanged: (_) => setState(() {}),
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
                          onChanged: (id) => setState(() {
                            _methodId = id;
                            _details = true;
                          }),
                        )
                      else
                        _Choice(
                          key: ValueKey('from-$_type-$_accountId'),
                          label: _isTransfer ? 'Da conta' : 'Conta',
                          value: _accountId,
                          options: {
                            for (final account in _accounts(_before?.accountId)) account.id: account.value.name,
                          },
                          emptyHint: 'Crie primeiro uma conta.',
                          onEmpty: () => context.push(Routes.newAccount),
                          onChanged: (id) => setState(() {
                            _accountId = id;
                            _details = true;
                          }),
                        ),
                      const SizedBox(height: 16),
                      if (_isTransfer)
                        _Choice(
                          key: ValueKey('to-$_toAccountId'),
                          label: 'Para a conta',
                          value: _toAccountId,
                          options: {
                            for (final account in _accounts(_toAccountId, isDestination: true))
                              account.id: account.value.name,
                          },
                          emptyHint: 'Crie primeiro outra conta.',
                          onEmpty: () => context.push(Routes.newAccount),
                          onChanged: _changeDestination,
                        ),
                      const SizedBox(height: 8),
                      DateField(label: 'Data', value: _date, onChanged: (date) => setState(() => _date = date)),
                      if (roundUp != null && roundUp.enabled) ..._roundUp(roundUp),
                      if (!_isTransfer) ...[
                        ThirdPartyField(
                          choice: _share,
                          thirdParties: setup.thirdParties,
                          keptId: _before?.thirdParty?.thirdPartyId,
                          amount: _amount,
                          onChanged: (share) => setState(() {
                            _share = share;
                            _details = true;
                          }),
                        ),
                        ..._sharePreview(),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _notes,
                        maxLength: 1000,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(labelText: 'Notas (opcional)', counterText: ''),
                      ),
                    ],
                    ..._cardMonth(context),
                    ..._cardPayment(),
                  ],
                ),
              ),
            ),
            // Above the keyboard, always in sight.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: _save, child: const Text(FinanceStrings.save)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Method or account, and the date: what is used if nobody opens the details.
  String _summary() => [
    _isExpense ? widget.setup.methods.find(_methodId)?.value.name : widget.setup.accounts.find(_accountId)?.value.name,
    _date == today() ? 'Hoje' : PtFormat.date(_date),
    if (_personName case final name?) 'por conta de $name',
  ].nonNulls.join(' · ');

  String? get _personName => widget.setup.thirdParties.find(_share.thirdPartyId)?.value.name;

  /// Without an amount there is nothing to divide yet: only the choice itself can be wrong.
  FinanceThirdPartyShare? _shareOf(ThirdPartyPart? part) => part?.shareOf(_amount ?? part.euros ?? const Money(100));

  /// Whose money it is, before saving it (RF-FIN-15).
  List<Widget> _sharePreview() {
    final amount = _amount;
    final share = _shareOf(_share.part);
    if (amount == null || share == null) return const [];
    return [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.people_outline),
        title: Text(
          FinanceStrings.share(_type, _personName ?? '—', part: share.shareCents, own: amount - share.shareCents),
        ),
      ),
    ];
  }

  Widget _categoryChip(BuildContext context, Categorization category) {
    final value = widget.setup.categories.find(category.categoryId)?.value;
    final isHistory = category.source == FinanceCategorySource.history;
    final origin = switch (category.source) {
      FinanceCategorySource.ruleCompound || FinanceCategorySource.ruleEntity => 'regra',
      FinanceCategorySource.history => 'Sugerido pelo histórico',
      _ => null,
    };
    final scheme = Theme.of(context).colorScheme;
    return ActionChip(
      avatar: Icon(value == null ? Icons.help_outline : categoryIcon(value.icon)),
      label: Text([value?.name ?? FinanceStrings.uncategorized, ?origin].join(' · ')),
      tooltip: 'Mudar a categoria',
      // A suggestion stands out: it is kept unless it is changed.
      backgroundColor: isHistory ? scheme.tertiaryContainer : null,
      onPressed: () => _pickCategory(category.categoryId),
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

  /// Where a payment goes, before saving it (RF-FIN-30).
  List<Widget> _cardPayment() {
    final account = _isTransfer ? widget.setup.accounts.find(_toAccountId) : null;
    final card = account?.value.creditCard;
    final amount = _amount;
    if (card == null || amount == null || !amount.isPositive) return const [];
    final payments = ref.read(ledgerActionsProvider).allocatePayment(account!, amount, widget.setup, before: _before);
    YearMonth monthOf(String id) =>
        widget.setup.statements.find(id)?.value.accountingMonth ?? CardStatement.of(today(), card).accountingMonth;
    return [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.credit_score),
        title: const Text('Para que extratos vai'),
        subtitle: Text(
          [
            for (final MapEntry(key: id, value: paid) in payments.entries)
              '${FinanceStrings.month(monthOf(id))}: ${PtFormat.money(paid)}',
          ].join('\n'),
        ),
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
