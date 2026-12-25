import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/receipts/receipt_reader.dart';
import '../../domain/receipts/receipt_reading.dart';
import '../providers.dart';
import '../strings.dart';
import 'feedback.dart';

/// "Digitalizar fatura" (RF-FIN-77): the scanner of the phone or a file. It only hands over what was
/// read; nothing is recorded.
class ReceiptButton extends ConsumerStatefulWidget {
  const ReceiptButton({super.key, required this.isKnown, required this.onRead});

  /// Whether an entity has this NIF.
  final bool Function(String nif) isKnown;
  final ValueChanged<ReceiptReading> onRead;

  @override
  ConsumerState<ReceiptButton> createState() => _ReceiptButtonState();
}

class _ReceiptButtonState extends ConsumerState<ReceiptButton> {
  var _busy = false;

  Future<void> _start() async {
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
    if (source == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final receipt = await ref.read(receiptActionsProvider).read(source, isKnown: widget.isKnown);
      if (receipt != null && mounted) widget.onRead(receipt);
    } on ReceiptException catch (failed) {
      if (mounted) showMessage(context, FinanceStrings.receiptIssue(failed.issue));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
