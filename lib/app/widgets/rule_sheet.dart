import 'package:castros_contracts/castros_contracts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/ledger/ledger_actions.dart';
import '../../domain/categorization/categorize.dart';
import '../providers.dart';

/// "Guardar como regra?" (RF-FIN-24) for the category of a stored transaction. Returns true when a
/// rule was created or changed; closing the sheet is "Só desta vez".
Future<bool> showRuleSheet(BuildContext context, FinanceTransaction tx, LedgerSetup setup) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _RuleSheet(tx: tx, setup: setup),
  );
  return saved ?? false;
}

class _RuleSheet extends ConsumerStatefulWidget {
  const _RuleSheet({required this.tx, required this.setup});

  final FinanceTransaction tx;
  final LedgerSetup setup;

  @override
  ConsumerState<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends ConsumerState<_RuleSheet> {
  late final _keyword = TextEditingController(text: suggestKeyword(widget.tx.description, widget.tx.entityName ?? ''));

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  void _always() {
    final tx = widget.tx;
    ref.read(rulesActionsProvider).learnEntity(widget.setup.rules, tx.entityId!, tx.type, tx.categoryId!);
    Navigator.pop(context, true);
  }

  void _whenDescription() {
    final tx = widget.tx;
    ref
        .read(rulesActionsProvider)
        .learnKeyword(widget.setup.rules, _keyword.text, tx.type, tx.categoryId!, entityId: tx.entityId);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final category = widget.setup.categories.find(tx.categoryId)?.value.name ?? '—';
    final keyword = normalizeText(_keyword.text);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Guardar como regra?', style: Theme.of(context).textTheme.titleLarge),
          Text('Usar «$category» nos próximos movimentos.'),
          const SizedBox(height: 16),
          if (tx.entityId != null) ...[
            FilledButton.tonal(onPressed: _always, child: Text('Sempre para ${tx.entityName}')),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _keyword,
            maxLength: 60,
            decoration: InputDecoration(
              labelText: 'Quando a descrição tiver…',
              counterText: '',
              helperMaxLines: 2,
              helperText: keyword.isNotEmpty && keyword.length < 3
                  ? 'Com menos de 3 letras, a regra apanha palavras a mais.'
                  : tx.entityId == null
                  ? 'Palavra, ou o início dela. Vale para qualquer comerciante.'
                  : 'Palavra, ou o início dela. Só em ${tx.entityName}.',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: keyword.isEmpty ? null : _whenDescription,
            child: const Text('Usar esta palavra'),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Só desta vez')),
        ],
      ),
    );
  }
}
