import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../strings.dart';

/// Loading and error states of a stream, the same on every screen.
class AsyncDocs<T> extends StatelessWidget {
  const AsyncDocs({super.key, required this.value, required this.builder});

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncValue(:final value?) => builder(context, value),
    AsyncError() => const Center(
      child: Padding(padding: EdgeInsets.all(24), child: Text(FinanceStrings.loadFailed)),
    ),
    _ => const Center(
      child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
    ),
  };
}

/// Shown above a list when some of its documents break their contract.
class InvalidNotice extends StatelessWidget {
  const InvalidNotice(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(Icons.error_outline, color: scheme.error),
      title: Text(FinanceStrings.invalidDocuments(count), style: TextStyle(color: scheme.error)),
    );
  }
}

/// Small cloud next to a change that has not reached the server yet.
class PendingIcon extends StatelessWidget {
  const PendingIcon({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Icon(
      Icons.cloud_upload_outlined,
      size: 18,
      color: Theme.of(context).colorScheme.outline,
      semanticLabel: FinanceStrings.pendingSync,
    ),
  );
}
