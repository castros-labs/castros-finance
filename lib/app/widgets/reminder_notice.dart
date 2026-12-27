import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// Only while Android does not let Finance show reminders.
class FinanceReminderNotice extends ConsumerWidget {
  const FinanceReminderNotice(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ReminderNotice(
    permission: ref.watch(alertSchedulerProvider),
    title: title,
    message: 'Toque para permitir as notificações da Finance.',
  );
}
