import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';
import 'setup_tiles.dart';

typedef PickedAccount = ({String id, bool remember});

/// Asks for one of the active accounts. [refusal] says why one cannot be used; [remember] is the
/// first answer to "Usar sempre esta conta", and null does not ask.
Future<PickedAccount?> showAccountSheet(
  BuildContext context, {
  required String title,
  String? detail,
  required DocList<FinanceAccount> accounts,
  required String action,
  String? selected,
  bool? remember,
  String? Function(FinanceAccount account)? refusal,
}) => showModalBottomSheet<PickedAccount>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _AccountSheet(
    title: title,
    detail: detail,
    accounts: [...accounts.docs.where((account) => !account.value.archived)],
    action: action,
    selected: selected,
    remember: remember,
    refusal: refusal,
  ),
);

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({
    required this.title,
    required this.detail,
    required this.accounts,
    required this.action,
    required this.selected,
    required this.remember,
    required this.refusal,
  });

  final String title;
  final String? detail;
  final List<Doc<FinanceAccount>> accounts;
  final String action;
  final String? selected;
  final bool? remember;
  final String? Function(FinanceAccount account)? refusal;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late var _selected = widget.accounts.any((account) => account.id == widget.selected) ? widget.selected : null;
  late var _remember = widget.remember ?? false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = widget.accounts.where((account) => account.id == _selected).firstOrNull;
    final refusal = account == null ? null : widget.refusal?.call(account.value);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(widget.title, style: theme.textTheme.titleLarge),
          ),
          if (widget.detail case final detail?)
            Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Text(detail)),
          const SizedBox(height: 8),
          if (widget.accounts.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('Ainda não há contas. Crie uma em Mais.')),
          RadioGroup<String>(
            groupValue: _selected,
            onChanged: (id) => setState(() => _selected = id),
            child: Column(
              children: [
                for (final Doc(:id, :value) in widget.accounts)
                  RadioListTile<String>(
                    value: id,
                    title: Text(value.name),
                    subtitle: Text(FinanceStrings.accountType(value.type)),
                    secondary: Icon(accountIcon(value.type), color: accountColor(value) ?? theme.colorScheme.primary),
                  ),
              ],
            ),
          ),
          if (refusal != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Semantics(
                liveRegion: true,
                child: Text(refusal, style: TextStyle(color: theme.colorScheme.error)),
              ),
            ),
          if (widget.remember != null)
            SwitchListTile(
              title: const Text('Usar sempre esta conta'),
              value: _remember,
              onChanged: (value) => setState(() => _remember = value),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: FilledButton(
              onPressed: account == null || refusal != null
                  ? null
                  : () => Navigator.pop(context, (id: account.id, remember: _remember)),
              child: Text(widget.action),
            ),
          ),
        ],
      ),
    );
  }
}
