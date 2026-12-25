import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../application/receipts/receipt_actions.dart';
import '../../domain/categorization/categorize.dart';
import '../../domain/ledger/accounting_month.dart';
import '../../domain/ledger/round_up.dart';
import '../../domain/ledger/third_party_share.dart';
import '../../domain/ledger/transaction_rules.dart';
import '../../domain/receipts/receipt_file.dart';
import '../../domain/receipts/receipt_reading.dart';
import '../providers.dart';
import '../routes.dart';
import '../strings.dart';
import 'category_icons.dart';
import 'category_picker.dart';
import 'date_field.dart';
import 'entity_field.dart';
import 'feedback.dart';
import 'receipt_button.dart';
import 'third_party_field.dart';

/// What the owner typed. [isPicked] is true when the category was chosen by hand; [suggestion] is
/// what the engine said. [receipt] is to be kept with the transaction.
typedef TransactionInput = ({TransactionDraft draft, Categorization suggestion, bool isPicked, ReceiptFile? receipt});

enum _ReceiptField { amount, date, entity }

/// Everything a transaction asks for (RF-FIN-09, 12, 13, 15). Shared by the transactions and by what
/// repeats every month. The page reads it with [TransactionFieldsState.submit].
class TransactionFields extends ConsumerStatefulWidget {
  const TransactionFields({
    super.key,
    this.initial,
    required this.setup,
    this.defaultMethodId,
    this.payment,
    this.isRecurring = false,
    this.changesAmount = false,
    this.children = const [],
  });

  /// Always the latest version. One that is not confirmed only fills the fields.
  final FinanceTransaction? initial;
  final LedgerSetup setup;
  final String? defaultMethodId;

  /// What "Pagar cartão" fills in.
  final ({Doc<FinanceAccount> card, Money? amount})? payment;

  /// Without a date, and without what depends on it. Nothing archived can be repeated.
  final bool isRecurring;

  /// Starts in the amount, ready to be replaced.
  final bool changesAmount;

  /// Fields of the page, validated with these.
  final List<Widget> children;

  @override
  ConsumerState<TransactionFields> createState() => TransactionFieldsState();
}

class TransactionFieldsState extends ConsumerState<TransactionFields> {
  final _form = GlobalKey<FormState>();

  FinanceTransaction? get _before => widget.initial;

  /// Had effects already: what did not change keeps what was stored, as in LedgerActions.
  FinanceTransaction? get _stored => _before?.status == FinanceTransactionStatus.confirmed ? _before : null;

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

  /// What the receipt filled in and nobody changed since (RF-FIN-81).
  final _read = <_ReceiptField>{};
  ReceiptReading? _receipt;
  String? _receiptNote;

  /// Kept on the phone until the transaction is saved, or the page closes.
  ReceiptFile? _file;
  late final ReceiptActions _receipts = ref.read(receiptActionsProvider);

  /// A new amount needs a new field, and one that was not read gets the focus.
  var _amountVersion = 0;
  final _entityFocus = FocusNode();

  /// The category of a credit note is not a choice of the owner: it teaches no rule.
  var _isRefund = false;

  static const _refunds = 'refunds';

  bool get _canRead => _before == null && widget.payment == null && !widget.isRecurring;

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
  void initState() {
    super.initState();
    _receipts; // `ref` is not available in dispose.
  }

  @override
  void dispose() {
    _setFile(null);
    _entity.dispose();
    _entityFocus.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Active documents, plus the one already chosen even if it was archived since (not when it will be
  /// used every month). A transfer goes to a card, never out of it.
  Iterable<Doc<FinanceAccount>> _accounts(String? selected, {bool isDestination = false}) =>
      widget.setup.accounts.docs.where(
        (account) =>
            (account.id == selected && !widget.isRecurring) ||
            (!account.value.archived &&
                (!_isTransfer || isDestination || TransactionRules.allowsTransferFrom(account.value.type))),
      );

  /// Account that the transaction moves: an expense takes it from the method.
  Doc<FinanceAccount>? get _account => widget.setup.accounts.find(
    _isExpense
        ? (_methodId == _stored?.paymentMethodId
              ? _stored?.accountId ?? widget.setup.methods.find(_methodId)?.value.accountId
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

  void _mark(_ReceiptField field, bool isRead) => isRead ? _read.add(field) : _read.remove(field);

  /// The field takes 80 characters.
  static String _short(String name) => name.length > 80 ? name.substring(0, 80).trim() : name;

  /// One that was saved is no longer there: the queue took it.
  void _setFile(ReceiptFile? file) {
    if (_file case final old?) unawaited(_receipts.drop(old));
    _file = file;
  }

  /// Fills what the receipt says. What the owner typed is only replaced if they say so.
  Future<void> _fillIn(ReadReceipt read) async {
    _setFile(read.file);
    final receipt = read.reading;
    final typed = _read.contains(_ReceiptField.amount) ? null : _amount;
    final amount = receipt.amount;
    final useAmount =
        amount != null &&
        (typed == null ||
            typed == amount ||
            await confirm(
              context,
              title: 'Valores diferentes',
              body: 'Usar ${PtFormat.money(amount)} da fatura ou manter ${PtFormat.money(typed)}?',
              action: 'Usar ${PtFormat.money(amount)}',
              dismiss: 'Manter ${PtFormat.money(typed)}',
            ));
    if (!mounted) return;

    final setup = widget.setup;
    final owner = LedgerActions.findEntityByNif(setup, receipt.issuerNif);
    final printed = receipt.printedName;
    final proposed =
        owner?.value.name ??
        (printed == null ? null : LedgerActions.findEntity(setup, printed)?.value.name ?? _short(printed));
    final keepsEntity = _entity.text.trim().isNotEmpty && !_read.contains(_ReceiptField.entity);
    final isOther = keepsEntity && owner != null && normalizeText(_entity.text) != owner.value.normalizedName;
    setState(() {
      final type = receipt.isRefund ? FinanceTransactionType.income : FinanceTransactionType.expense;
      if (!receipt.isEmpty && _type != type) _changeType(type);
      if (_isRefund) _picked = null;
      _isRefund = receipt.isRefund;
      if (_isRefund && setup.categories.find(_refunds)?.value.archived == false) {
        _picked = (categoryId: _refunds, source: FinanceCategorySource.manual, ruleId: null);
      }
      _receipt = receipt;
      // What an earlier receipt filled in goes away with it.
      if (useAmount || _read.contains(_ReceiptField.amount)) _amount = amount;
      _mark(_ReceiptField.amount, useAmount);
      _amountVersion++;
      if (receipt.date != null || _read.contains(_ReceiptField.date)) _date = receipt.date ?? today();
      _mark(_ReceiptField.date, receipt.date != null);
      if (!keepsEntity) {
        _entity.text = proposed ?? '';
        _mark(_ReceiptField.entity, proposed != null);
      }
      _receiptNote = [
        if (receipt.qrIssue case final issue?) '${FinanceStrings.fiscalQrIssue(issue)}: foi lido o texto.',
        for (final warning in receipt.warnings) FinanceStrings.receiptWarning(warning),
        if (receipt.isEmpty)
          FinanceStrings.receiptEmpty
        else if (receipt.date == null)
          FinanceStrings.receiptDateMissing,
        if (read.file == null) FinanceStrings.receiptTooBig,
        if (isOther) 'O NIF da fatura é de «${owner.value.name}».',
      ].join(' ');
    });
    if (_amount != null && _entity.text.isEmpty) _entityFocus.requestFocus();
  }

  Categorization _suggestion() => LedgerActions.suggest(
    widget.setup,
    type: _type,
    description: _description.text,
    entityName: _entity.text,
    entity: _knownEntity,
  );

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
    setState(() {
      _isRefund = false;
      _picked = choice.id == null
          ? uncategorized
          : (categoryId: choice.id, source: FinanceCategorySource.manual, ruleId: null);
    });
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
    _isRefund = false;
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

  /// Null when something is wrong, with the first error in sight.
  Future<TransactionInput?> submit() async {
    final wrong = _form.currentState!.validateGranularly();
    if (wrong.isNotEmpty) {
      // The form is longer than the screen.
      await Scrollable.ensureVisible(wrong.first.context, alignment: 0.3);
      return null;
    }
    final suggestion = _suggestion();
    return (
      draft: TransactionDraft(
        type: _type,
        amount: _amount!,
        // What repeats has no date of its own: it is checked as if it were made today.
        date: widget.isRecurring ? today() : _date,
        description: _description.text,
        entityName: _entity.text,
        issuerNif: _receipt?.issuerNif,
        legalName: _receipt?.printedName,
        methodId: _methodId,
        accountId: _accountId,
        toAccountId: _toAccountId,
        category: _category(suggestion),
        skipRoundUp: _skipRoundUp,
        thirdParty: _share.part,
        notes: _notes.text,
      ),
      suggestion: suggestion,
      isPicked: _picked != null && !_isRefund,
      receipt: _isTransfer ? null : _file,
    );
  }

  @override
  Widget build(BuildContext context) {
    final setup = widget.setup;
    final isNew = _before == null;
    final cash = setup.accounts.docs
        .where((account) => !account.value.archived && account.value.type == FinanceAccountType.cash)
        .firstOrNull;
    final methods = setup.methods.docs.where(
      (method) => !method.value.archived || (method.id == _before?.paymentMethodId && !widget.isRecurring),
    );
    final category = _category(_suggestion());
    // Nothing required stays hidden.
    final isShareWrong = _share.thirdPartyId != null && _shareOf(_share.part) == null;
    final isIncomplete =
        _isTransfer || isShareWrong || (_isExpense ? setup.methods.find(_methodId) == null : _accountId == null);
    final showDetails = _details || isIncomplete;
    final roundUp = _isExpense ? setup.methods.find(_methodId)?.value.roundUp : null;
    // Not a lazy list: a field out of sight still has to be validated.
    return Form(
      key: _form,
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: EuroField(
                    key: ValueKey(_amountVersion),
                    label: 'Valor',
                    helperText: _read.contains(_ReceiptField.amount) ? FinanceStrings.fromReceipt : null,
                    autofocus: _amountVersion == 0 ? isNew || widget.changesAmount : _amount == null,
                    initialValue: _amount,
                    validator: (value) => value.isZero ? 'O valor tem de ser maior do que zero.' : null,
                    onChanged: (value) => setState(() {
                      _amount = value;
                      _read.remove(_ReceiptField.amount);
                    }),
                  ),
                ),
                if (_canRead && !_isTransfer) ...[
                  const SizedBox(width: 8),
                  ReceiptButton(
                    isKnown: (nif) => LedgerActions.findEntityByNif(widget.setup, nif) != null,
                    onRead: _fillIn,
                  ),
                ],
              ],
            ),
            if (_file != null && !_isTransfer)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('Fatura anexada'),
                subtitle: const Text('Vai para o Google Drive ao guardar.'),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Não guardar a fatura',
                  onPressed: () => setState(() => _setFile(null)),
                ),
              ),
            if (_receiptNote case final note? when note.isNotEmpty)
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.info_outline), title: Text(note)),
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
                newHint: widget.isRecurring ? 'Novo: é criado com o primeiro movimento.' : 'Novo: é criado ao guardar.',
                isKnown: _knownEntity != null || (_entity.text.isNotEmpty && _entity.text == _before?.entityName),
                focusNode: _entityFocus,
                isFromReceipt: _read.contains(_ReceiptField.entity),
                onChanged: () => setState(() => _read.remove(_ReceiptField.entity)),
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
                validator: (text) => _isTransfer && (text ?? '').trim().isEmpty ? FinanceStrings.required : null,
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
                  options: {for (final account in _accounts(_before?.accountId)) account.id: account.value.name},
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
                    for (final account in _accounts(_toAccountId, isDestination: true)) account.id: account.value.name,
                  },
                  emptyHint: 'Crie primeiro outra conta.',
                  onEmpty: () => context.push(Routes.newAccount),
                  onChanged: _changeDestination,
                ),
              const SizedBox(height: 8),
              if (!widget.isRecurring)
                DateField(
                  label: 'Data',
                  value: _date,
                  isFromReceipt: _read.contains(_ReceiptField.date),
                  onChanged: (date) => setState(() {
                    _date = date;
                    _read.remove(_ReceiptField.date);
                  }),
                ),
              if (roundUp != null && roundUp.enabled) ..._roundUp(roundUp),
              if (!_isTransfer) ...[
                ThirdPartyField(
                  choice: _share,
                  thirdParties: setup.thirdParties,
                  keptId: widget.isRecurring ? null : _before?.thirdParty?.thirdPartyId,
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
            if (!widget.isRecurring) ...[..._cardMonth(context), ..._cardPayment()],
            ...widget.children,
          ],
        ),
      ),
    );
  }

  /// Method or account, and the date: what is used if nobody opens the details.
  String _summary() => [
    _isExpense ? widget.setup.methods.find(_methodId)?.value.name : widget.setup.accounts.find(_accountId)?.value.name,
    if (!widget.isRecurring) _date == today() ? 'Hoje' : PtFormat.date(_date),
    if (_read.contains(_ReceiptField.date)) FinanceStrings.fromReceipt,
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
    final before = _stored;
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
    final payments = ref.read(ledgerActionsProvider).allocatePayment(account!, amount, widget.setup, before: _stored);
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
    final before = _stored;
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
