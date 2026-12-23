import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/date_field.dart';
import '../../app/widgets/feedback.dart';
import '../../application/doc.dart';
import '../../domain/setup/setup_rules.dart';

/// Creates or edits an account; [newCard] starts a credit card.
class AccountFormPage extends ConsumerWidget {
  const AccountFormPage({super.key, this.id, this.newCard = false});

  final String? id;
  final bool newCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncDocs(
      value: ref.watch(accountsProvider),
      builder: (context, accounts) {
        final account = accounts.find(id);
        if (id != null && account == null) {
          // Deleted here or on another device while the page was open.
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(FinanceStrings.issue(SetupIssue.accountNotFound))),
          );
        }
        return _AccountForm(key: ValueKey(id), initial: account, accounts: accounts, isNewCard: newCard);
      },
    );
  }
}

class _AccountForm extends ConsumerStatefulWidget {
  const _AccountForm({super.key, required this.initial, required this.accounts, required this.isNewCard});

  final Doc<FinanceAccount>? initial;
  final DocList<FinanceAccount> accounts;
  final bool isNewCard;

  @override
  ConsumerState<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends ConsumerState<_AccountForm> {
  final _form = GlobalKey<FormState>();

  /// The version the form was opened with: only what changes against it is written.
  late final _before = widget.initial;
  late final _name = TextEditingController(text: _before?.value.name);
  late final _institution = TextEditingController(text: _before?.value.institution);
  late var _type =
      _before?.value.type ?? (widget.isNewCard ? FinanceAccountType.creditCard : FinanceAccountType.checking);
  late var _openingDate = _before?.value.openingDate ?? today();
  late var _inNetWorth = _before?.value.includeInNetWorth ?? true;
  late var _buffer = _before?.value.operationalBufferCents;
  late var _color = _before?.value.color;

  /// As typed: the debt of a card is entered as a positive amount.
  late Money? _opening = switch (_before?.value) {
    final account? => _isCard ? -account.openingBalanceCents : account.openingBalanceCents,
    null => Money.zero,
  };

  late Money? _limit = _before?.value.creditCard?.limitCents;
  late var _closingDay = _before?.value.creditCard?.closingDay ?? SetupRules.defaultClosingDay;
  late var _paymentDay = _before?.value.creditCard?.paymentDay ?? SetupRules.defaultPaymentDay;
  late var _paymentAccountId = _before?.value.creditCard?.paymentAccountId;
  var _busy = false;

  bool get _isCard => _type == FinanceAccountType.creditCard;

  static const _colors = ['#0F766E', '#1D4ED8', '#7C3AED', '#BE185D', '#B91C1C', '#C2410C', '#A16207', '#4D7C0F'];

  @override
  void dispose() {
    _name.dispose();
    _institution.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final opening = _opening ?? Money.zero;
    final balance = _isCard ? -opening : opening;
    final institution = _institution.text.trim();
    final account = FinanceAccount(
      name: _name.text.trim(),
      type: _type,
      institution: institution.isEmpty ? null : institution,
      openingBalanceCents: balance,
      openingDate: _openingDate,
      balanceCents: balance,
      operationalBufferCents: SetupRules.holdsBuffer(_type) ? _buffer : null,
      includeInNetWorth: _inNetWorth,
      creditCard: _isCard
          ? FinanceCreditCard(
              limitCents: _limit ?? Money.zero,
              closingDay: _closingDay,
              paymentDay: _paymentDay,
              paymentAccountId: _paymentAccountId,
            )
          : null,
      color: _color,
      order: _before?.value.order ?? SetupRules.nextOrder(widget.accounts.docs.map((a) => a.value.order)),
      archived: _before?.value.archived ?? false,
      schemaVersion: 1,
    );
    // A later opening date asks the server first.
    setState(() => _busy = true);
    try {
      final saved = await attempt(context, () async {
        final statements = await ref.read(statementsProvider.future);
        await ref.read(setupActionsProvider).saveAccount(account, statements: statements, before: _before);
      });
      if (!saved || !mounted) return;
      // The first card is the first thing with a reminder (RF-FIN-33).
      if (_isCard && _before == null) {
        await ref.read(alertSchedulerProvider).requestPermission();
        ref.invalidate(alertsAllowedProvider);
      }
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archive(Doc<FinanceAccount> account) async {
    final archive = !account.value.archived;
    if (archive && !account.value.balanceCents.isZero) {
      final confirmed = await confirm(
        context,
        title: 'Arquivar conta com saldo?',
        body:
            '«${account.value.name}» ainda tem ${PtFormat.money(account.value.balanceCents)}. '
            'Deixa de aparecer nas escolhas, mas o histórico mantém-se.',
        action: FinanceStrings.archive,
      );
      if (!confirmed || !mounted) return;
    }
    ref.read(setupActionsProvider).setAccountArchived(account, archived: archive);
    context.pop();
  }

  Future<void> _delete(Doc<FinanceAccount> account) async {
    final confirmed = await confirm(
      context,
      title: 'Apagar conta?',
      body: '«${account.value.name}» é apagada de vez. Só é possível se nunca tiver sido usada.',
      action: FinanceStrings.delete,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final deleted = await attempt(context, () async {
      final statements = await ref.read(statementsProvider.future);
      await ref.read(setupActionsProvider).deleteAccount(account.id, statements: statements);
    });
    if (!mounted) return;
    if (deleted) {
      context.pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.accounts.find(_before?.id);
    final payers = [
      for (final account in widget.accounts.docs)
        if (account.value.type != FinanceAccountType.creditCard &&
            (!account.value.archived || account.id == _paymentAccountId))
          account,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(switch ((current, _isCard)) {
          (null, true) => 'Novo cartão',
          (null, false) => 'Nova conta',
          (_, true) => 'Editar cartão',
          (_, false) => 'Editar conta',
        }),
        actions: [
          if (current != null)
            PopupMenuButton<Future<void> Function(Doc<FinanceAccount>)>(
              enabled: !_busy,
              onSelected: (action) => action(current),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _archive,
                  child: Text(current.value.archived ? FinanceStrings.unarchive : FinanceStrings.archive),
                ),
                PopupMenuItem(value: _delete, child: const Text(FinanceStrings.delete)),
              ],
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nome', counterText: ''),
              validator: (text) => (text ?? '').trim().isEmpty ? FinanceStrings.required : null,
            ),
            const SizedBox(height: 16),
            if (!_isCard) ...[
              DropdownButtonFormField<FinanceAccountType>(
                initialValue: _type,
                decoration: InputDecoration(
                  labelText: 'Tipo',
                  helperText: _before == null ? null : 'O tipo não muda depois de criar a conta.',
                ),
                items: [
                  for (final type in FinanceAccountType.values)
                    if (type != FinanceAccountType.creditCard)
                      DropdownMenuItem(value: type, child: Text(FinanceStrings.accountType(type))),
                ],
                onChanged: _before == null ? (type) => setState(() => _type = type ?? _type) : null,
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _institution,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Banco ou corretora (opcional)', counterText: ''),
            ),
            const SizedBox(height: 16),
            EuroField(
              label: _isCard ? 'Dívida na abertura' : 'Saldo de abertura',
              helperText: _isCard ? 'O que já devia no cartão nessa data. 0 se não devia nada.' : null,
              initialValue: _opening,
              allowNegative: !_isCard,
              onChanged: (value) => _opening = value,
            ),
            const SizedBox(height: 8),
            DateField(
              label: 'Data de abertura',
              value: _openingDate,
              onChanged: (date) => setState(() => _openingDate = date),
            ),
            if (_isCard) ...[
              const SizedBox(height: 8),
              EuroField(label: 'Limite do cartão', initialValue: _limit, onChanged: (value) => _limit = value),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _DayField(label: 'Dia de fecho', initial: _closingDay, onChanged: (d) => _closingDay = d),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _DayField(
                      label: 'Dia de pagamento',
                      initial: _paymentDay,
                      onChanged: (d) => _paymentDay = d,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: payers.any((a) => a.id == _paymentAccountId) ? _paymentAccountId : null,
                decoration: const InputDecoration(labelText: 'Conta que paga o extrato (opcional)'),
                items: [
                  const DropdownMenuItem(child: Text('Nenhuma')),
                  for (final account in payers) DropdownMenuItem(value: account.id, child: Text(account.value.name)),
                ],
                onChanged: (id) => _paymentAccountId = id,
              ),
            ],
            if (SetupRules.holdsBuffer(_type)) ...[
              const SizedBox(height: 8),
              EuroField(
                label: 'Buffer (opcional)',
                helperText: 'Valor que quer manter sempre nesta conta.',
                initialValue: _buffer,
                isRequired: false,
                onChanged: (value) => _buffer = value,
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Conta para o património'),
              value: _inNetWorth,
              onChanged: (value) => setState(() => _inNetWorth = value),
            ),
            const SizedBox(height: 8),
            Text('Cor', style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final (index, hex) in <String?>[null, ..._colors].indexed)
                  ChoiceChip(
                    label: hex == null
                        ? const Text('Nenhuma')
                        : Icon(
                            Icons.circle,
                            color: Color(0xFF000000 | int.parse(hex.substring(1), radix: 16)),
                            semanticLabel: 'Cor $index',
                          ),
                    selected: _color == hex,
                    onSelected: (_) => setState(() => _color = hex),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _busy ? null : _save, child: const Text(FinanceStrings.save)),
          ],
        ),
      ),
    );
  }
}

/// Day of the month, 1 to 31.
class _DayField extends StatelessWidget {
  const _DayField({required this.label, required this.initial, required this.onChanged});

  final String label;
  final int initial;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: '$initial',
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
    decoration: InputDecoration(labelText: label),
    validator: (text) => switch (int.tryParse(text ?? '')) {
      final day? when day >= 1 && day <= 31 => null,
      _ => 'Entre 1 e 31.',
    },
    onChanged: (text) {
      if (int.tryParse(text) case final day?) onChanged(day);
    },
  );
}
