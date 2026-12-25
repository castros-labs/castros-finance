import 'package:castros_core/castros_core.dart';

import 'app/app.dart';
import 'data/firestore/receipt_target.dart';

/// One entry point for both flavors: the environment comes from
/// `--dart-define-from-file=env/<flavor>.json` (see dart-defines.example.json).
Future<void> main() =>
    bootstrapCastrosApp(module: CastrosModule.finance, app: const FinanceApp(), uploadWorker: sendReceipts);

/// Started by Android, also with the app closed.
@pragma('vm:entry-point')
void sendReceipts() => DriveUploads.runWorker(() => const ReceiptTarget());
