import 'package:castros_core/castros_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/ledger/transaction_rules.dart';
import '../../domain/setup/setup_rules.dart';
import '../strings.dart';

/// Above the ＋ and "Guardar" buttons. Over them, the tap for the next expense would land on
/// "Desfazer" and delete the last one.
const _aboveButtons = EdgeInsets.fromLTRB(16, 0, 16, 96);

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, margin: _aboveButtons));
}

/// Message with "Desfazer" for 10 seconds (RF-FIN-20). It outlives the page that shows it.
void showUndo(BuildContext context, String text, VoidCallback undo) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        margin: _aboveButtons,
        duration: const Duration(seconds: 10),
        persist: false,
        action: SnackBarAction(label: 'Desfazer', onPressed: undo),
      ),
    );
}

/// Runs a change. A refusal is shown to the owner and returns false.
Future<bool> attempt(BuildContext context, Future<void> Function() change) async {
  try {
    await change();
    return true;
  } on SetupException catch (refused) {
    if (context.mounted) showMessage(context, FinanceStrings.issue(refused.issue));
    return false;
  } on LedgerException catch (refused) {
    if (context.mounted) showMessage(context, FinanceStrings.ledgerIssue(refused.issue));
    return false;
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  String dismiss = CoreStrings.cancel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(dismiss)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
      ],
    ),
  );
  return confirmed ?? false;
}
