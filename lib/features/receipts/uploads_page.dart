import 'dart:async';

import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/feedback.dart';

/// "Faturas por enviar" (RF-FIN-82): what waits for Google Drive on this phone, and what failed.
class UploadsPage extends ConsumerWidget {
  const UploadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uploads = ref.watch(uploadsProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text(FinanceStrings.uploads)),
      body: uploads == null
          ? const Center(child: CircularProgressIndicator())
          : uploads.isEmpty
          ? const Center(
              child: Padding(padding: EdgeInsets.all(32), child: Text('Nada por enviar.')),
            )
          : ListView(children: [for (final upload in uploads) _tile(context, ref, upload)]),
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, Upload upload) {
    final isFailed = upload.state == UploadState.failed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(
            upload.kind == UploadKind.trash ? Icons.delete_outline : Icons.cloud_upload_outlined,
            color: isFailed ? Theme.of(context).colorScheme.error : null,
          ),
          title: Text(upload.name),
          subtitle: Text(FinanceStrings.uploadState(upload)),
        ),
        if (isFailed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(onPressed: () => unawaited(_discard(context, ref, upload)), child: const Text('Descartar')),
                FilledButton.tonal(
                  onPressed: () => unawaited(ref.read(driveUploadsProvider).retry(upload)),
                  child: const Text('Repetir'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _discard(BuildContext context, WidgetRef ref, Upload upload) async {
    final keeper = ref.read(receiptKeeperProvider);
    final confirmed = await confirm(
      context,
      title: 'Descartar?',
      body: upload.kind == UploadKind.trash
          ? 'A fatura já saiu do movimento, mas fica no Google Drive.'
          : 'A fatura perde-se. O movimento não muda.',
      action: 'Descartar',
    );
    if (confirmed) await keeper.discard(upload);
  }
}
