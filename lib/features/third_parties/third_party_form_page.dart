import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/async_docs.dart';
import '../../app/widgets/feedback.dart';
import '../../application/doc.dart';

/// Name of a person and what was to settle before the first transaction (RF-FIN-17).
class ThirdPartyFormPage extends ConsumerWidget {
  const ThirdPartyFormPage({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncDocs(
    value: ref.watch(thirdPartiesProvider),
    builder: (context, people) {
      final person = people.find(id);
      if (id != null && person == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Esta pessoa já não existe.')),
        );
      }
      return _ThirdPartyForm(key: ValueKey(id), initial: person, people: people);
    },
  );
}

class _ThirdPartyForm extends ConsumerStatefulWidget {
  const _ThirdPartyForm({super.key, required this.initial, required this.people});

  /// Always the latest version: the balance follows the opening one by the difference.
  final Doc<FinanceThirdParty>? initial;
  final DocList<FinanceThirdParty> people;

  @override
  ConsumerState<_ThirdPartyForm> createState() => _ThirdPartyFormState();
}

class _ThirdPartyFormState extends ConsumerState<_ThirdPartyForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.value.name);
  late final Money _initialOpening = widget.initial?.value.openingBalanceCents ?? Money.zero;
  late Money? _opening = _initialOpening.isZero ? null : _initialOpening.abs();
  late bool _iOwe = _initialOpening.isNegative;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final opening = _opening ?? Money.zero;
    final saved = await attempt(
      context,
      () async => ref
          .read(thirdPartyActionsProvider)
          .save(_name.text, _iOwe ? -opening : opening, thirdParties: widget.people, before: widget.initial),
    );
    if (saved && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.initial == null ? 'Nova pessoa' : 'Editar pessoa')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _name,
            autofocus: widget.initial == null,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nome', counterText: ''),
            validator: (text) => (text ?? '').trim().isEmpty ? FinanceStrings.required : null,
          ),
          const SizedBox(height: 24),
          Text('O que já havia por acertar', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Deve-me')),
              ButtonSegment(value: true, label: Text('Devo')),
            ],
            selected: {_iOwe},
            showSelectedIcon: false,
            onSelectionChanged: (values) => setState(() => _iOwe = values.single),
          ),
          const SizedBox(height: 12),
          EuroField(
            label: 'Saldo inicial (opcional)',
            initialValue: _opening,
            isRequired: false,
            helperText: 'De antes do primeiro movimento registado na app.',
            onChanged: (value) => _opening = value,
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text(FinanceStrings.save)),
        ],
      ),
    ),
  );
}
