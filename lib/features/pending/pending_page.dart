import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/pending_list.dart';

/// Where the reminder opens (RF-FIN-18, 71): over the page on screen, so nothing half filled is lost.
class PendingPage extends ConsumerWidget {
  const PendingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text(FinanceStrings.pending)),
    body: AsyncDocs(
      value: ref.watch(pendingProvider),
      builder: (context, pending) => pending.isEmpty
          ? const Center(
              child: Padding(padding: EdgeInsets.all(32), child: Text('Nada por confirmar.')),
            )
          : ListView(padding: const EdgeInsets.only(bottom: 88), children: const [PendingList()]),
    ),
  );
}
