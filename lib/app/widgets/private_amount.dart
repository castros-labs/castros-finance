import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// An amount of the home screen: "•••" while the owner hides them.
class PrivateAmount extends ConsumerWidget {
  const PrivateAmount(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PrivateText(text, isHidden: ref.watch(hideAmountsProvider), style: style);
}
