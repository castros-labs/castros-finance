import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/feedback.dart';
import '../../application/setup/setup_repository.dart';
import '../../domain/setup/setup_rules.dart';

/// Creates or edits a payment method and its Round Up (RF-FIN-05, 35).
class MethodFormPage extends ConsumerWidget {
  const MethodFormPage({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final methods = ref.watch(methodsProvider);
    final settings = ref.watch(settingsProvider);
    return AsyncDocs(
      value: ref.watch(accountsProvider),
      builder: (context, accounts) => AsyncDocs(
        value: methods,
        builder: (context, methods) => AsyncDocs(
          value: settings,
          builder: (context, settings) {
            final method = methods.find(id);
            if (id != null && method == null) {
              return Scaffold(
                appBar: AppBar(),
                body: const Center(child: Text('Este método já não existe.')),
              );
            }
            return _MethodForm(
              key: ValueKey(id),
              initial: method,
              methods: methods,
              accounts: accounts,
              defaultId: settings.value.defaultPaymentMethodId,
            );
          },
        ),
      ),
    );
  }
}

class _MethodForm extends ConsumerStatefulWidget {
  const _MethodForm({
    super.key,
    required this.initial,
    required this.methods,
    required this.accounts,
    required this.defaultId,
  });

  final Doc<FinancePaymentMethod>? initial;
  final DocList<FinancePaymentMethod> methods;
  final DocList<FinanceAccount> accounts;
  final String? defaultId;

  @override
  ConsumerState<_MethodForm> createState() => _MethodFormState();
}

class _MethodFormState extends ConsumerState<_MethodForm> {
  final _form = GlobalKey<FormState>();
  late final _before = widget.initial;
  late final _name = TextEditingController(text: _before?.value.name);
  late var _accountId = _before?.value.accountId;
  late var _kind = _before?.value.kind ?? FinancePaymentMethodKind.debitCard;
  late var _roundUp = _before?.value.roundUp?.enabled ?? false;
  late final bool _wasDefault = _before != null && _before.id == widget.defaultId;

  /// The first method becomes the default one.
  late bool _makeDefault = _wasDefault || widget.defaultId == null;
  var _busy = false;

  FinanceAccountType? get _accountType => widget.accounts.find(_accountId)?.value.type;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _chooseAccount(String? id) => setState(() {
    _accountId = id;
    final type = _accountType;
    if (type == null) return;
    if (_before == null || !SetupRules.allowsKind(_kind, type)) _kind = SetupRules.defaultKind(type);
    if (!SetupRules.allowsRoundUp(type)) _roundUp = false;
  });

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final accountId = _accountId!;
    final previous = _before?.value.roundUp;
    final destination = SetupRules.roundUpPortfolioId(accountId);
    final type = _accountType;
    // Turned off, the configuration stays: past Round Ups still point to the same portfolio.
    final keepsRoundUp = _roundUp || (previous?.destinationPortfolioId == destination);
    final method = FinancePaymentMethod(
      name: _name.text.trim(),
      accountId: accountId,
      kind: _kind,
      roundUp: type != null && SetupRules.allowsRoundUp(type) && keepsRoundUp
          ? FinanceRoundUp(
              enabled: _roundUp,
              stepCents: previous?.stepCents ?? SetupRules.roundUpStep,
              multiplier: previous?.multiplier ?? SetupRules.roundUpMultiplier,
              destinationPortfolioId: destination,
            )
          : null,
      order: _before?.value.order ?? SetupRules.nextOrder(widget.methods.docs.map((m) => m.value.order)),
      archived: _before?.value.archived ?? false,
      schemaVersion: 1,
    );
    final saved = await attempt(
      context,
      () async => ref
          .read(setupActionsProvider)
          .saveMethod(method, accounts: widget.accounts, makeDefault: _makeDefault && !_wasDefault, before: _before),
    );
    if (saved && mounted) context.pop();
  }

  void _archive(Doc<FinancePaymentMethod> method) {
    ref.read(setupActionsProvider).setMethodArchived(method, archived: !method.value.archived, isDefault: _wasDefault);
    context.pop();
  }

  Future<void> _delete(Doc<FinancePaymentMethod> method) async {
    final confirmed = await confirm(
      context,
      title: 'Apagar método?',
      body: '«${method.value.name}» é apagado de vez. Só é possível se nunca tiver sido usado.',
      action: FinanceStrings.delete,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final deleted = await attempt(
      context,
      () => ref.read(setupActionsProvider).deleteMethod(method.id, isDefault: _wasDefault),
    );
    if (!mounted) return;
    if (deleted) {
      context.pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.methods.find(_before?.id);
    final type = _accountType;
    final accounts = [
      for (final account in widget.accounts.docs)
        if (!account.value.archived || account.id == _accountId) account,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(current == null ? 'Novo método' : 'Editar método'),
        actions: [
          if (current != null)
            PopupMenuButton<void Function(Doc<FinancePaymentMethod>)>(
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
            DropdownButtonFormField<String>(
              initialValue: accounts.any((a) => a.id == _accountId) ? _accountId : null,
              decoration: const InputDecoration(labelText: 'Conta debitada'),
              items: [
                for (final account in accounts) DropdownMenuItem(value: account.id, child: Text(account.value.name)),
              ],
              validator: (id) => id == null ? 'Escolha a conta.' : null,
              onChanged: _chooseAccount,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<FinancePaymentMethodKind>(
              // The account can change the kind, and the field only reads initialValue once.
              key: ValueKey(_accountId),
              initialValue: _kind,
              decoration: const InputDecoration(labelText: 'Tipo'),
              items: [
                for (final kind in FinancePaymentMethodKind.values)
                  DropdownMenuItem(value: kind, child: Text(FinanceStrings.methodKind(kind))),
              ],
              validator: (kind) => kind != null && type != null && !SetupRules.allowsKind(kind, type)
                  ? 'Só com uma conta de cartão de crédito.'
                  : null,
              onChanged: (kind) => setState(() => _kind = kind ?? _kind),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Round Up'),
              subtitle: Text(
                type == null || SetupRules.allowsRoundUp(type)
                    ? 'Arredonda cada despesa ao euro seguinte e soma a diferença ao investido.'
                    : 'Só com contas à ordem ou de corretora.',
              ),
              value: _roundUp,
              onChanged: type != null && SetupRules.allowsRoundUp(type)
                  ? (value) => setState(() => _roundUp = value)
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Método pré-definido'),
              subtitle: Text(
                _wasDefault
                    ? 'Para mudar, marque outro método como pré-definido.'
                    : 'Já vem escolhido ao registar uma despesa.',
              ),
              value: _makeDefault,
              onChanged: _wasDefault ? null : (value) => setState(() => _makeDefault = value),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _busy ? null : _save, child: const Text(FinanceStrings.save)),
          ],
        ),
      ),
    );
  }
}
