import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/feedback.dart';
import '../../app/widgets/setup_tiles.dart';
import '../../application/doc.dart';
import '../../domain/setup/setup_rules.dart';

enum _Step {
  accounts('Contas', 'Onde tem dinheiro: carteira, bancos, corretoras, poupanças. Indique o saldo de hoje.'),
  cards('Cartões de crédito', 'Só os de crédito. Os de débito são métodos de pagamento.'),
  methods('Métodos de pagamento', 'Como paga, e que conta cada um debita. Um deles fica pré-definido.'),
  categories('Categorias', 'As 23 categorias iniciais. Pode mudar-lhes o nome, arquivar e criar outras.'),
  buffers('Buffers', 'O valor que quer manter sempre em cada conta. Conta para a Calculadora.');

  const _Step(this.title, this.help);

  final String title;
  final String help;
}

/// Setup wizard (RF-FIN-01). Every step writes its data at once, so it can be left at any point; the
/// phone only remembers the step.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const _stepKey = 'finance.onboardingStep';

  late var _step =
      _Step.values[(ref.read(sharedPreferencesProvider).getInt(_stepKey) ?? 0).clamp(0, _Step.values.length - 1)];

  Future<void> _go(_Step step) async {
    setState(() => _step = step);
    await ref.read(sharedPreferencesProvider).setInt(_stepKey, step.index);
  }

  Future<void> _finish() async {
    ref.read(setupActionsProvider).completeOnboarding();
    await ref.read(sharedPreferencesProvider).remove(_stepKey);
    if (!mounted) return;
    showMessage(context, 'Configuração concluída. Pode mudar tudo em Mais.');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _step == _Step.values.last;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuração inicial')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: (_step.index + 1) / _Step.values.length),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Passo ${_step.index + 1} de ${_Step.values.length}', style: theme.textTheme.labelLarge),
                Text(_step.title, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(_step.help),
              ],
            ),
          ),
          Expanded(
            child: switch (_step) {
              _Step.accounts => const _AccountsStep(cards: false),
              _Step.cards => const _AccountsStep(cards: true),
              _Step.methods => const _MethodsStep(),
              _Step.categories => const _CategoriesStep(),
              _Step.buffers => const _BuffersStep(),
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_step.index > 0)
                TextButton(onPressed: () => _go(_Step.values[_step.index - 1]), child: const Text('Anterior')),
              const Spacer(),
              FilledButton(
                onPressed: isLast ? _finish : () => _go(_Step.values[_step.index + 1]),
                child: Text(isLast ? 'Concluir' : (_hasData ? 'Continuar' : 'Saltar')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _hasData => switch (_step) {
    _Step.accounts => ref.watch(accountsProvider).value?.docs.any((a) => !_isCard(a)) ?? false,
    _Step.cards => ref.watch(accountsProvider).value?.docs.any(_isCard) ?? false,
    _Step.methods => ref.watch(methodsProvider).value?.docs.isNotEmpty ?? false,
    _Step.categories => ref.watch(categoriesProvider).value?.docs.isNotEmpty ?? false,
    _Step.buffers => true,
  };
}

bool _isCard(Doc<FinanceAccount> account) => account.value.type == FinanceAccountType.creditCard;

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: OutlinedButton.icon(onPressed: onPressed, icon: const Icon(Icons.add), label: Text(label)),
  );
}

class _AccountsStep extends ConsumerWidget {
  const _AccountsStep({required this.cards});

  final bool cards;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(accountsProvider),
    builder: (context, accounts) => ListView(
      children: [
        InvalidNotice(accounts.invalid),
        for (final account in accounts.docs)
          if (_isCard(account) == cards && !account.value.archived) AccountTile(account, opensForm: true),
        _AddButton(
          label: cards ? 'Adicionar cartão' : 'Adicionar conta',
          onPressed: () => context.push(cards ? Routes.newCard : Routes.newAccount),
        ),
      ],
    ),
  );
}

class _MethodsStep extends ConsumerWidget {
  const _MethodsStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value;
    final defaultId = ref.watch(settingsProvider).value?.value.defaultPaymentMethodId;
    final hasAccounts = accounts?.docs.any((a) => !a.value.archived) ?? false;
    return AsyncDocs(
      value: ref.watch(methodsProvider),
      builder: (context, methods) => ListView(
        children: [
          InvalidNotice(methods.invalid),
          for (final method in methods.docs)
            if (!method.value.archived)
              MethodTile(
                method,
                account: accounts?.find(method.value.accountId)?.value,
                isDefault: method.id == defaultId,
              ),
          _AddButton(label: 'Adicionar método', onPressed: hasAccounts ? () => context.push(Routes.newMethod) : null),
          if (!hasAccounts)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Crie primeiro uma conta.', textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}

class _CategoriesStep extends ConsumerStatefulWidget {
  const _CategoriesStep();

  @override
  ConsumerState<_CategoriesStep> createState() => _CategoriesStepState();
}

class _CategoriesStepState extends ConsumerState<_CategoriesStep> {
  var _busy = false;

  Future<void> _create() async {
    setState(() => _busy = true);
    await attempt(context, () => ref.read(setupActionsProvider).createInitialCategories());
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AsyncDocs(
    value: ref.watch(categoriesProvider),
    builder: (context, categories) {
      final missing = financeCategoriesSeed.keys.where((id) => categories.find(id) == null).length;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InvalidNotice(categories.invalid),
          if (missing > 0)
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _create,
              icon: _busy
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add),
              label: Text(
                missing == financeCategoriesSeed.length
                    ? 'Criar as ${financeCategoriesSeed.length} categorias'
                    : 'Criar as que faltam ($missing)',
              ),
            )
          else
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.check_circle_outline, color: Theme.of(context).colorScheme.primary),
              title: Text('${categories.docs.length} categorias criadas'),
            ),
          const SizedBox(height: 8),
          if (categories.docs.isNotEmpty)
            OutlinedButton(onPressed: () => context.push(Routes.categories), child: const Text('Rever categorias')),
          if (missing == 0)
            OutlinedButton(
              onPressed: () => context.push(Routes.starterRules),
              child: const Text('${FinanceStrings.starterRules} (opcional)'),
            ),
        ],
      );
    },
  );
}

class _BuffersStep extends ConsumerWidget {
  const _BuffersStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(accountsProvider),
    builder: (context, accounts) {
      final eligible = [
        for (final account in accounts.docs)
          if (SetupRules.holdsBuffer(account.value.type) && !account.value.archived) account,
      ];
      if (eligible.isEmpty) return const Center(child: Text('Não há contas à ordem, de corretora ou numerário.'));
      return ListView(
        children: [
          for (final account in eligible)
            ListTile(
              leading: Icon(accountIcon(account.value.type)),
              title: Text(account.value.name),
              trailing: Text(switch (account.value.operationalBufferCents) {
                final buffer? => PtFormat.money(buffer),
                null => 'Sem buffer',
              }),
              onTap: () => _edit(context, ref, account),
            ),
        ],
      );
    },
  );

  Future<void> _edit(BuildContext context, WidgetRef ref, Doc<FinanceAccount> account) async {
    final form = GlobalKey<FormState>();
    Money? buffer = account.value.operationalBufferCents ?? SetupRules.defaultBuffer;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(account.value.name),
        content: Form(
          key: form,
          child: EuroField(
            label: 'Buffer',
            helperText: 'Deixe vazio para não ter buffer.',
            initialValue: buffer,
            isRequired: false,
            autofocus: true,
            onChanged: (value) => buffer = value,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text(CoreStrings.cancel)),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text(FinanceStrings.save),
          ),
        ],
      ),
    );
    if (saved ?? false) ref.read(setupActionsProvider).setBuffer(account, buffer);
  }
}
