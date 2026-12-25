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
import '../../app/widgets/transaction_tile.dart';
import '../../application/doc.dart';
import '../../application/ledger/ledger_actions.dart';
import '../../domain/ledger/third_party_share.dart';
import '../../domain/ledger/transaction_rules.dart';

/// Money received from a person, or paid to them, to settle a balance (RF-FIN-16). New with
/// [thirdPartyId]; [id] opens one that exists.
class SettlementFormPage extends ConsumerWidget {
  const SettlementFormPage({super.key, this.id, this.thirdPartyId});

  final String? id;
  final String? thirdPartyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setup = ref.watch(ledgerSetupProvider);
    final settings = ref.watch(settingsProvider).value;
    if (setup == null || settings == null) return _page(const CircularProgressIndicator());
    if (id == null) {
      final person = setup.thirdParties.find(thirdPartyId);
      if (person == null) return _page(const Text('Esta pessoa já não existe.'));
      final method = setup.methods.find(settings.value.defaultPaymentMethodId);
      return _SettlementForm(setup: setup, person: person, defaultAccountId: method?.value.accountId);
    }
    return AsyncDocs(
      value: ref.watch(transactionProvider(id!)),
      builder: (context, tx) {
        if (tx == null) return _page(const Text('Este movimento já não existe.'));
        final person = setup.thirdParties.find(tx.value.thirdParty?.thirdPartyId);
        final isSettlement = tx.value.type == FinanceTransactionType.settlement;
        if (person == null || !isSettlement || !TransactionRules.isEditable(tx.value)) {
          return _page(const Text('Este movimento não se edita aqui.'));
        }
        return _SettlementForm(key: ValueKey(id), initial: tx, setup: setup, person: person, defaultAccountId: null);
      },
    );
  }

  static Widget _page(Widget body) => Scaffold(
    appBar: AppBar(title: const Text('Acerto')),
    body: Center(child: body),
  );
}

class _SettlementForm extends ConsumerStatefulWidget {
  const _SettlementForm({
    super.key,
    this.initial,
    required this.setup,
    required this.person,
    required this.defaultAccountId,
  });

  /// Always the latest version: its effects are the ones an edit reverses.
  final Doc<FinanceTransaction>? initial;
  final LedgerSetup setup;
  final Doc<FinanceThirdParty> person;
  final String? defaultAccountId;

  @override
  ConsumerState<_SettlementForm> createState() => _SettlementFormState();
}

class _SettlementFormState extends ConsumerState<_SettlementForm> {
  final _form = GlobalKey<FormState>();

  FinanceTransaction? get _before => widget.initial?.value;
  Money get _balance => widget.person.value.balanceCents;

  /// It starts with what settles the balance.
  late var _direction =
      _before?.direction ?? (_balance.isNegative ? FinanceDirection.outgoing : FinanceDirection.incoming);
  late Money? _amount = _before?.amountCents ?? (_balance.isZero ? null : _balance.abs());
  late var _accountId = _before?.accountId ?? _firstAccount();
  late var _date = _before?.transactionDate ?? today();
  late final _notes = TextEditingController(text: _before?.notes);
  var _busy = false;

  /// Active accounts that are not cards, plus the one already chosen.
  Iterable<Doc<FinanceAccount>> get _accounts => widget.setup.accounts.docs.where(
    (account) =>
        account.id == _before?.accountId ||
        (!account.value.archived && TransactionRules.allowsSettlement(account.value.type)),
  );

  /// The account of the default method, or the only one there is.
  String? _firstAccount() {
    final ids = [for (final account in _accounts) account.id];
    if (ids.contains(widget.defaultAccountId)) return widget.defaultAccountId;
    return ids.length == 1 ? ids.single : null;
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  /// What a settlement does to the balance: what is received stops being owed.
  static Money _effect(FinanceDirection direction, Money amount) =>
      direction == FinanceDirection.incoming ? -amount : amount;

  Money? get _balanceAfter {
    final amount = _amount;
    if (amount == null) return null;
    final before = _before;
    final old = before == null ? Money.zero : _effect(before.direction!, before.amountCents);
    return _balance - old + _effect(_direction, amount);
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final setup = widget.setup;
    final actions = ref.read(ledgerActionsProvider);
    final person = widget.person;
    late final Doc<FinanceTransaction> saved;
    final accepted = await attempt(
      context,
      () async => saved = actions.save(
        TransactionDraft(
          type: FinanceTransactionType.settlement,
          amount: _amount!,
          date: _date,
          description: _before?.description ?? FinanceStrings.settlementWith(person.value.name),
          accountId: _accountId,
          thirdParty: ThirdPartyPart.percent(person.id, 100),
          direction: _direction,
          notes: _notes.text,
        ),
        setup,
        before: widget.initial,
      ),
    );
    if (!accepted || !mounted) return;
    _busy = true;
    if (widget.initial == null) {
      showUndo(context, 'Guardado · ${signedAmount(saved.value)}', () => actions.delete(saved, setup));
    } else {
      showMessage(context, 'Guardado');
    }
    context.pop();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final tx = widget.initial!;
    final setup = widget.setup;
    final actions = ref.read(ledgerActionsProvider);
    late final Doc<FinanceTransaction> deleted;
    if (!await attempt(context, () async => deleted = actions.delete(tx, setup)) || !mounted) return;
    _busy = true;
    showUndo(context, 'Acerto eliminado.', () => actions.undoDelete(deleted, setup));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = [..._accounts];
    final after = _balanceAfter;
    return Scaffold(
      appBar: AppBar(
        title: Text(FinanceStrings.settlementWith(widget.person.value.name)),
        actions: [
          if (widget.initial != null)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar acerto', onPressed: _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<FinanceDirection>(
                segments: const [
                  ButtonSegment(value: FinanceDirection.incoming, label: Text('Recebi')),
                  ButtonSegment(value: FinanceDirection.outgoing, label: Text('Paguei')),
                ],
                selected: {_direction},
                showSelectedIcon: false,
                onSelectionChanged: (values) => setState(() => _direction = values.single),
              ),
              const SizedBox(height: 16),
              EuroField(
                label: 'Valor',
                initialValue: _amount,
                validator: (value) => value.isZero ? 'O valor tem de ser maior do que zero.' : null,
                onChanged: (value) => setState(() => _amount = value),
              ),
              const SizedBox(height: 16),
              if (accounts.isEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.add_circle_outline),
                  title: const Text('Crie primeiro uma conta.'),
                  onTap: () => context.push(Routes.newAccount),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: accounts.any((account) => account.id == _accountId) ? _accountId : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _direction == FinanceDirection.incoming ? 'Entra na conta' : 'Sai da conta',
                  ),
                  items: [
                    for (final account in accounts)
                      DropdownMenuItem(value: account.id, child: Text(account.value.name)),
                  ],
                  validator: (id) => id == null ? FinanceStrings.required : null,
                  onChanged: (id) => setState(() => _accountId = id),
                ),
              const SizedBox(height: 8),
              DateField(label: 'Data', value: _date, onChanged: (date) => setState(() => _date = date)),
              TextFormField(
                controller: _notes,
                maxLength: 1000,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Notas (opcional)', counterText: ''),
              ),
              const SizedBox(height: 8),
              if (after != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.handshake_outlined),
                  title: const Text('Depois deste acerto'),
                  subtitle: Text(FinanceStrings.thirdPartyBalance(after)),
                ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text(FinanceStrings.save)),
            ],
          ),
        ),
      ),
    );
  }
}
