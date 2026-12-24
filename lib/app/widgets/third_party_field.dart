import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../strings.dart';
import '../../application/doc.dart';
import '../../domain/ledger/third_party_share.dart';

enum ShareMode { all, half, percent, euros }

/// What is chosen in "Por conta de". The form keeps it, so closing the details loses nothing.
final class ShareChoice {
  const ShareChoice({this.thirdPartyId, this.mode = ShareMode.all, this.percent, this.euros});

  factory ShareChoice.of(FinanceThirdPartyShare? stored) {
    if (stored == null) return const ShareChoice();
    final id = stored.thirdPartyId;
    if (stored.fixed ?? false) return ShareChoice(thirdPartyId: id, mode: ShareMode.euros, euros: stored.shareCents);
    return switch (stored.sharePct) {
      100 => ShareChoice(thirdPartyId: id),
      50 => ShareChoice(thirdPartyId: id, mode: ShareMode.half),
      final percent => ShareChoice(thirdPartyId: id, mode: ShareMode.percent, percent: percent),
    };
  }

  final String? thirdPartyId;
  final ShareMode mode;
  final int? percent;
  final Money? euros;

  bool get isOther => mode == ShareMode.percent || mode == ShareMode.euros;

  /// Null without a person, and while the percentage or the euros are missing.
  ThirdPartyPart? get part => switch ((thirdPartyId, mode)) {
    (final id?, ShareMode.all) => ThirdPartyPart.percent(id, 100),
    (final id?, ShareMode.half) => ThirdPartyPart.percent(id, 50),
    (final id?, ShareMode.percent) when percent != null => ThirdPartyPart.percent(id, percent!),
    (final id?, ShareMode.euros) when euros != null => ThirdPartyPart.euros(id, euros!),
    _ => null,
  };

  ShareChoice withPerson(String? id) => ShareChoice(thirdPartyId: id, mode: mode, percent: percent, euros: euros);
  ShareChoice withMode(ShareMode mode) =>
      ShareChoice(thirdPartyId: thirdPartyId, mode: mode, percent: percent, euros: euros);
  ShareChoice withPercent(int? value) =>
      ShareChoice(thirdPartyId: thirdPartyId, mode: mode, percent: value, euros: euros);
  ShareChoice withEuros(Money? value) =>
      ShareChoice(thirdPartyId: thirdPartyId, mode: mode, percent: percent, euros: value);
}

/// "Por conta de" and how much of it: all, half, or another percentage or amount (RF-FIN-15).
class ThirdPartyField extends StatelessWidget {
  const ThirdPartyField({
    super.key,
    required this.choice,
    required this.thirdParties,
    required this.keptId,
    required this.amount,
    required this.onChanged,
  });

  final ShareChoice choice;
  final DocList<FinanceThirdParty> thirdParties;

  /// The person already in the transaction: offered even if archived since.
  final String? keptId;
  final Money? amount;
  final ValueChanged<ShareChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    final people = [
      for (final person in thirdParties.docs)
        if (!person.value.archived || person.id == keptId) person,
    ];
    final selected = choice.thirdPartyId;
    if (people.isEmpty && selected == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.person_add_outlined),
        title: const Text(FinanceStrings.onBehalfOf),
        subtitle: const Text('Crie uma pessoa para dividir este movimento.'),
        onTap: () => context.push(Routes.newThirdParty),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: FinanceStrings.onBehalfOf),
                items: [
                  const DropdownMenuItem(child: Text('Ninguém')),
                  for (final person in people) DropdownMenuItem(value: person.id, child: Text(person.value.name)),
                  if (selected != null && !people.any((person) => person.id == selected))
                    DropdownMenuItem(value: selected, child: const Text('—')),
                ],
                validator: (id) =>
                    id == null || people.any((person) => person.id == id) ? null : 'Escolha outra pessoa.',
                onChanged: (id) => onChanged(choice.withPerson(id)),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.person_add_outlined),
              tooltip: 'Nova pessoa',
              onPressed: () => context.push(Routes.newThirdParty),
            ),
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 12),
          SegmentedButton<ShareMode>(
            segments: const [
              ButtonSegment(value: ShareMode.all, label: Text('100%')),
              ButtonSegment(value: ShareMode.half, label: Text('50/50')),
              ButtonSegment(value: ShareMode.percent, label: Text('Outro')),
            ],
            selected: {choice.isOther ? ShareMode.percent : choice.mode},
            showSelectedIcon: false,
            onSelectionChanged: (modes) => onChanged(choice.withMode(modes.single)),
          ),
        ],
        if (selected != null && choice.isOther) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: choice.mode == ShareMode.euros ? _euros() : _percent()),
              const SizedBox(width: 12),
              SegmentedButton<ShareMode>(
                segments: const [
                  ButtonSegment(value: ShareMode.percent, label: Text('%'), tooltip: 'Em percentagem'),
                  ButtonSegment(value: ShareMode.euros, label: Text('€'), tooltip: 'Em euros'),
                ],
                selected: {choice.mode},
                showSelectedIcon: false,
                onSelectionChanged: (modes) => onChanged(choice.withMode(modes.single)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _percent() => TextFormField(
    key: const ValueKey(ShareMode.percent),
    initialValue: choice.percent?.toString(),
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
    decoration: const InputDecoration(labelText: 'Parte da pessoa', suffixText: '%'),
    validator: (text) {
      final value = int.tryParse(text ?? '');
      return value == null || value < 1 || value > 100 ? 'Indique de 1 a 100.' : null;
    },
    onChanged: (text) => onChanged(choice.withPercent(int.tryParse(text))),
  );

  Widget _euros() => EuroField(
    key: const ValueKey(ShareMode.euros),
    label: 'Parte da pessoa',
    initialValue: choice.euros,
    validator: (value) {
      if (value.isZero) return 'Indique mais do que zero.';
      final amount = this.amount;
      return amount != null && value > amount ? 'Maior do que o movimento.' : null;
    },
    onChanged: (value) => onChanged(choice.withEuros(value)),
  );
}
