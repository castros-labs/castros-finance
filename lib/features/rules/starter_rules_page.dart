import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/feedback.dart';

/// The 13 optional rules with generic words, to add the ones the owner wants. Opened from the setup
/// wizard and from the rules.
class StarterRulesPage extends ConsumerStatefulWidget {
  const StarterRulesPage({super.key});

  @override
  ConsumerState<StarterRulesPage> createState() => _StarterRulesPageState();
}

class _StarterRulesPageState extends ConsumerState<StarterRulesPage> {
  final _skipped = <String>{};

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value;
    return AsyncDocs(
      value: ref.watch(rulesProvider),
      builder: (context, rules) {
        final missing = [
          for (final MapEntry(key: id, value: rule) in financeCategoryRulesSeed.entries)
            if (rules.find(id) == null && categories?.find(rule.categoryId)?.value.archived == false) id,
        ];
        final chosen = [...missing.where((id) => !_skipped.contains(id))];
        return Scaffold(
          appBar: AppBar(title: const Text(FinanceStrings.starterRules)),
          body: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Quando a descrição tem a palavra, a categoria fica escolhida. Pode desligá-las depois.'),
              ),
              if (categories != null && categories.docs.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('Crie primeiro as categorias.')),
              for (final MapEntry(key: id, value: rule) in financeCategoryRulesSeed.entries)
                CheckboxListTile(
                  title: Text('«${rule.keyword}»'),
                  subtitle: Text(
                    '→ ${categories?.find(rule.categoryId)?.value.name ?? '—'}'
                    '${rules.find(id) == null ? '' : ' · já adicionada'}',
                  ),
                  value: rules.find(id) != null || chosen.contains(id),
                  onChanged: missing.contains(id)
                      ? (add) => setState(() => add! ? _skipped.remove(id) : _skipped.add(id))
                      : null,
                ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: chosen.isEmpty
                    ? null
                    : () {
                        ref.read(rulesActionsProvider).addStarters(rules, chosen);
                        showMessage(
                          context,
                          chosen.length == 1 ? '1 regra adicionada.' : '${chosen.length} regras adicionadas.',
                        );
                        context.pop();
                      },
                child: Text(missing.isEmpty ? 'Nada por adicionar' : 'Adicionar (${chosen.length})'),
              ),
            ),
          ),
        );
      },
    );
  }
}
