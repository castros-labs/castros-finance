import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// Only while Android does not let the app show reminders.
class ReminderNotice extends ConsumerWidget {
  const ReminderNotice(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(alertsAllowedProvider).value ?? true) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.notifications_off_outlined),
      title: Text(title),
      subtitle: const Text('Toque para permitir as notificações da Finance.'),
      onTap: () async {
        final scheduler = ref.read(alertSchedulerProvider);
        // Android stops asking after two refusals.
        if (!await scheduler.requestPermission()) await scheduler.openSettings();
        ref.invalidate(alertsAllowedProvider);
      },
    );
  }
}
