import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../application/doc.dart';

/// Categorisation rules: search and switch on or off (RF-FIN-27). They are created from a
/// transaction; the full management is in the Hub.
class RulesPage extends ConsumerStatefulWidget {
  const RulesPage({super.key});

  @override
  ConsumerState<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends ConsumerState<RulesPage> {
  var _search = '';

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value;
    final entities = ref.watch(entitiesProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Regras'),
        actions: [
          TextButton(
            onPressed: () => context.push(Routes.starterRules),
            child: const Text(FinanceStrings.starterRules),
          ),
        ],
      ),
      body: AsyncDocs(
        value: ref.watch(rulesProvider),
        builder: (context, rules) {
          final wanted = normalizeText(_search);
          final shown = [
            for (final rule in rules.docs)
              if (_describe(rule.value, entities, categories) case final text
                  when normalizeText('${text.title} ${text.category}').contains(wanted))
                (rule: rule, text: text),
          ];
          return Column(
            children: [
              InvalidNotice(rules.invalid),
              if (rules.docs.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Pesquisar regras',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (text) => setState(() => _search = text),
                    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                  ),
                ),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            rules.docs.isEmpty
                                ? 'Ainda não há regras. A app aprende-as quando muda a categoria de um movimento.'
                                : 'Nenhuma regra com esta pesquisa.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView(children: [for (final (:rule, :text) in shown) _tile(rule, text)]),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(Doc<FinanceCategoryRule> rule, _RuleText text) => SwitchListTile(
    title: Row(
      children: [
        Flexible(child: Text(text.title)),
        if (rule.pending) const PendingIcon(),
      ],
    ),
    subtitle: Text('→ ${text.category} · ${_uses(rule.value.hits ?? 0)}'),
    value: rule.value.enabled,
    onChanged: (enabled) => ref.read(rulesActionsProvider).setEnabled(rule, enabled),
  );

  static String _uses(int hits) => switch (hits) {
    0 => 'ainda não usada',
    1 => 'usada 1 vez',
    _ => 'usada $hits vezes',
  };
}

typedef _RuleText = ({String title, String category});

_RuleText _describe(FinanceCategoryRule rule, DocList<FinanceEntity>? entities, DocList<FinanceCategory>? categories) {
  final entity = entities?.find(rule.entityId)?.value.name ?? 'Comerciante apagado';
  final category = categories?.find(rule.categoryId)?.value;
  final type = rule.transactionType == null ? '' : ' (${FinanceStrings.transactionType(rule.transactionType!)})';
  return (
    title: switch (rule.kind) {
      FinanceRuleKind.entityKeyword => '$entity + «${rule.keyword}»$type',
      FinanceRuleKind.globalKeyword => '«${rule.keyword}»$type',
      FinanceRuleKind.entityType => '$entity$type',
    },
    category: category == null ? '—' : '${category.name}${category.archived ? ' (arquivada)' : ''}',
  );
}
