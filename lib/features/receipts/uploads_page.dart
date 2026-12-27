import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';

/// "Faturas por enviar" (RF-FIN-82): what waits for Google Drive on this phone, and what failed.
class ReceiptUploadsPage extends ConsumerWidget {
  const ReceiptUploadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => UploadsPage(
    title: 'Faturas por enviar',
    discardText: (upload) => upload.kind == UploadKind.trash
        ? 'A fatura já saiu do movimento, mas fica no Google Drive.'
        : 'A fatura perde-se. O movimento não muda.',
    onDiscard: ref.read(receiptKeeperProvider).discard,
  );
}
