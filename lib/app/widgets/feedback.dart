import 'package:castros_core/castros_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/ledger/transaction_rules.dart';
import '../../domain/setup/setup_rules.dart';
import '../strings.dart';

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
