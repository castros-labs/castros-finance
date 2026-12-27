import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/bridge_list.dart';
import '../../app/widgets/pending_list.dart';
import '../../app/widgets/reminder_notice.dart';

/// Where the reminders open (RF-FIN-18, 71, 72): over the page on screen, so nothing half filled is
/// lost.
class PendingPage extends ConsumerWidget {
  const PendingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bridge = ref.watch(bridgeEventsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(FinanceStrings.pending)),
      body: AsyncDocs(
        value: ref.watch(pendingProvider),
        builder: (context, pending) => AsyncDocs(
          value: bridge,
          builder: (context, events) {
            final hasEvents = events.docs.isNotEmpty || events.invalid > 0;
            if (pending.isEmpty && !hasEvents) {
              return const Center(
                child: Padding(padding: EdgeInsets.all(32), child: Text('Nada por confirmar.')),
              );
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                const FinanceReminderNotice('Lembretes desligados'),
                if (hasEvents) ...[
                  _title(context, FinanceStrings.tech),
                  InvalidNotice(events.invalid),
                  const BridgeList(),
                ],
                if (pending.isNotEmpty) ...[
                  if (hasEvents) _title(context, FinanceStrings.recurring),
                  const PendingList(),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleSmall)),
  );
}
