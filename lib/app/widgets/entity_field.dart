import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';

/// Merchant of a transaction: the recent ones to tap, a search while typing, and a new one when the
/// name does not exist yet (RF-FIN-09, 11).
class EntityField extends StatelessWidget {
  const EntityField({
    super.key,
    required this.controller,
    required this.entities,
    required this.isKnown,
    required this.newHint,
    required this.onChanged,
    required this.validator,
    this.focusNode,
    this.isFromReceipt = false,
  });

  static const _shown = 6;

  final TextEditingController controller;

  /// Latest used first.
  final List<Doc<FinanceEntity>> entities;

  /// The name typed is an entity that exists.
  final bool isKnown;

  /// Under a name that does not exist yet.
  final String newHint;
  final VoidCallback onChanged;
  final FormFieldValidator<String> validator;
  final FocusNode? focusNode;
  final bool isFromReceipt;

  /// What starts with the text comes before what only contains it.
  List<Doc<FinanceEntity>> _matches() {
    final wanted = normalizeText(controller.text);
    if (wanted.isEmpty) return [...entities.take(_shown)];
    if (isKnown) return const [];
    bool starts(Doc<FinanceEntity> e) => e.value.normalizedName.startsWith(wanted);
    final found = entities.where((e) => e.value.normalizedName.contains(wanted));
    return [...found.where(starts), ...found.where((e) => !starts(e))].take(_shown).toList();
  }

  void _choose(BuildContext context, String name) {
    controller.text = name;
    // The keyboard has done its work: the category and the button are what comes next.
    FocusScope.of(context).unfocus();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = controller.text.trim().isEmpty;
    final matches = _matches();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Comerciante',
            counterText: '',
            helperText: isEmpty || (isKnown && !isFromReceipt)
                ? null
                : [if (isFromReceipt) FinanceStrings.fromReceipt, if (!isKnown) newHint].join(' · '),
            suffixIcon: isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Limpar comerciante',
                    onPressed: () {
                      controller.clear();
                      onChanged();
                    },
                  ),
          ),
          validator: validator,
          onChanged: (_) => onChanged(),
        ),
        if (matches.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (final entity in matches)
                  ActionChip(
                    label: Text(entity.value.name, overflow: TextOverflow.ellipsis),
                    onPressed: () => _choose(context, entity.value.name),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
