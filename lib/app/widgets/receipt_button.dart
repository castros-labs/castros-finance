import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/receipts/receipt_actions.dart';
import '../../application/receipts/receipt_reader.dart';
import '../providers.dart';
import '../strings.dart';

/// Asks where the receipt comes from, the scanner of the phone or a file, and runs [read]. Null when
/// the owner gave up or it could not be opened, which is shown here.
Future<ReadReceipt?> pickReceipt(
  BuildContext context,
  Future<ReadReceipt?> Function(ReceiptSource source) read, {
  required VoidCallback onStart,
}) async {
  FocusScope.of(context).unfocus();
  final source = await showModalBottomSheet<ReceiptSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.document_scanner_outlined),
            title: const Text('Digitalizar'),
            onTap: () => Navigator.pop(context, ReceiptSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.attach_file),
            title: const Text('Escolher ficheiro'),
            subtitle: const Text('PDF ou imagem'),
            onTap: () => Navigator.pop(context, ReceiptSource.file),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  onStart();
  try {
    return await read(source);
  } on ReceiptException catch (failed) {
    if (context.mounted) showMessage(context, FinanceStrings.receiptIssue(failed.issue));
    return null;
  }
}

/// "Digitalizar fatura" (RF-FIN-77). It only hands over what was read; nothing is recorded.
class ReceiptButton extends ConsumerStatefulWidget {
  const ReceiptButton({super.key, required this.isKnown, required this.onRead});

  /// Whether an entity has this NIF.
  final bool Function(String nif) isKnown;
  final ValueChanged<ReadReceipt> onRead;

  @override
  ConsumerState<ReceiptButton> createState() => _ReceiptButtonState();
}

class _ReceiptButtonState extends ConsumerState<ReceiptButton> {
  var _busy = false;

  Future<void> _start() async {
    final actions = ref.read(receiptActionsProvider);
    final receipt = await pickReceipt(
      context,
      (source) => actions.read(source, isKnown: widget.isKnown),
      onStart: () => setState(() => _busy = true),
    );
    if (!mounted) {
      if (receipt?.file case final file?) await actions.drop(file);
      return;
    }
    setState(() => _busy = false);
    if (receipt != null) widget.onRead(receipt);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    icon: _busy
        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.photo_camera_outlined),
    tooltip: 'Digitalizar fatura',
    onPressed: _busy ? null : _start,
  );
}
