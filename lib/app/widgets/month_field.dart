import 'package:castros_contracts/castros_contracts.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';

/// Row that opens a choice of month, from [first] on.
class MonthField extends StatelessWidget {
  const MonthField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.text,
    required this.first,
    required this.onChanged,
    this.onCleared,
  });

  final IconData icon;
  final String label;
  final YearMonth? value;

  /// What is shown for [value], or for none.
  final String text;
  final YearMonth first;
  final ValueChanged<YearMonth> onChanged;

  /// Only when the month is optional.
  final VoidCallback? onCleared;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDialog<YearMonth>(
      context: context,
      builder: (context) => _MonthDialog(label: label, value: value, first: first),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(label),
    subtitle: Text(text),
    trailing: value == null || onCleared == null
        ? null
        : IconButton(icon: const Icon(Icons.close), tooltip: 'Tirar o último mês', onPressed: onCleared),
    onTap: () => _pick(context),
  );
}

class _MonthDialog extends StatefulWidget {
  const _MonthDialog({required this.label, required this.value, required this.first});

  final String label;
  final YearMonth? value;
  final YearMonth first;

  @override
  State<_MonthDialog> createState() => _MonthDialogState();
}

class _MonthDialogState extends State<_MonthDialog> {
  late var _year = (widget.value ?? widget.first).year;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.label),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Ano anterior',
              onPressed: _year > widget.first.year ? () => setState(() => _year--) : null,
            ),
            Expanded(
              child: Text('$_year', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Ano seguinte',
              onPressed: () => setState(() => _year++),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (var month = 1; month <= 12; month++)
              ChoiceChip(
                label: Text(FinanceStrings.monthName(month)),
                showCheckmark: false,
                selected: YearMonth(_year, month) == widget.value,
                onSelected: YearMonth(_year, month).isBefore(widget.first)
                    ? null
                    : (_) => Navigator.pop(context, YearMonth(_year, month)),
              ),
          ],
        ),
      ],
    ),
  );
}
