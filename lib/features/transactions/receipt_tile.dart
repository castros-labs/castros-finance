import 'dart:async';

import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/feedback.dart';
import '../../app/widgets/receipt_button.dart';
import '../../application/doc.dart';
import '../../application/receipts/receipt_keeper.dart';

/// The receipt of a transaction that exists (RF-FIN-77, 82, 83): attach, see or remove it. No field
/// of the transaction changes.
class ReceiptTile extends ConsumerStatefulWidget {
  const ReceiptTile(this.tx, {super.key});

  final Doc<FinanceTransaction> tx;

  @override
  ConsumerState<ReceiptTile> createState() => _ReceiptTileState();
}

class _ReceiptTileState extends ConsumerState<ReceiptTile> {
  var _busy = false;

  Future<void> _attach() async {
    final actions = ref.read(receiptActionsProvider);
    final keeper = ref.read(receiptKeeperProvider);
    final uploads = ref.read(driveUploadsProvider);
    final read = await pickReceipt(context, actions.readToAttach, onStart: () => setState(() => _busy = true));
    if (mounted) setState(() => _busy = false);
    if (read == null) return;
    final file = read.file;
    if (file == null) {
      if (mounted) showMessage(context, FinanceStrings.receiptTooBig);
      return;
    }
    if (!mounted) return actions.drop(file);
    final tx = widget.tx;
    if (!await keeper.attach(tx, file)) {
      if (mounted) showMessage(context, FinanceStrings.receiptNotKept);
      return;
    }
    final total = read.reading.amount;
    if (mounted && total != null && total != tx.value.amountCents) {
      showMessage(
        context,
        'A fatura é de ${PtFormat.money(total)} e o movimento de ${PtFormat.money(tx.value.amountCents)}. '
        'O movimento não mudou.',
      );
    }
    await uploads.askOnce();
  }

  Future<void> _open(String link) async {
    final opened = await ref.read(receiptActionsProvider).show(link);
    if (!opened && mounted) showMessage(context, 'Não há nenhuma app para abrir a fatura.');
  }

  Future<void> _remove({required bool isSent}) async {
    final keeper = ref.read(receiptKeeperProvider);
    final confirmed = await confirm(
      context,
      title: 'Remover fatura?',
      body: isSent
          ? 'O movimento não muda. A fatura vai para o lixo do Google Drive, onde fica 30 dias.'
          : 'O movimento não muda. A fatura ainda não foi enviada e perde-se.',
      action: 'Remover',
    );
    // The latest: it may have been sent while the question was open.
    if (confirmed && mounted) await keeper.remove(widget.tx);
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final receipt = tx.value.receipt;
    final isWaiting = tx.value.receiptPending ?? false;
    if (receipt == null && !isWaiting) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _busy
            ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.attach_file),
        title: const Text('Anexar fatura'),
        onTap: _busy ? null : () => unawaited(_attach()),
      );
    }
    final target = ReceiptKeeper.targetOf(tx.id);
    final uploads = ref.watch(uploadsProvider).value;
    final upload = uploads?.where((item) => item.target == target && item.kind == UploadKind.upload).firstOrNull;
    final remove = IconButton(
      icon: const Icon(Icons.delete_outline),
      tooltip: 'Remover fatura',
      onPressed: () => unawaited(_remove(isSent: receipt != null)),
    );
    return receipt != null
        ? ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Ver fatura'),
            subtitle: const Text('No Google Drive'),
            trailing: remove,
            onTap: () => unawaited(_open(receipt.webViewLink)),
          )
        : ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_upload_outlined),
            title: const Text('Fatura pendente'),
            subtitle: uploads == null
                ? null
                : Text(
                    upload == null
                        ? 'Não está neste telemóvel. Se não for enviada por outro, remova-a.'
                        : FinanceStrings.uploadState(upload),
                  ),
            trailing: remove,
          );
  }
}
