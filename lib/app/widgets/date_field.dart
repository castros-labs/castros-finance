import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../strings.dart';

/// Row that opens the calendar. Future dates cannot be chosen.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isFromReceipt = false,
  });

  final String label;
  final LisbonDate value;
  final ValueChanged<LisbonDate> onChanged;
  final bool isFromReceipt;

  Future<void> _pick(BuildContext context) async {
    final last = today();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(value.year, value.month, value.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(last.year, last.month, last.day),
    );
    if (picked != null) onChanged(LisbonDate(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.event_outlined),
    title: Text(label),
    subtitle: Text([PtFormat.date(value), if (isFromReceipt) FinanceStrings.fromReceipt].join(' · ')),
    onTap: () => _pick(context),
  );
}
