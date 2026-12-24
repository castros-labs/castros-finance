import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// An amount of the home screen: "•••" while the owner hides them.
class PrivateText extends ConsumerWidget {
  const PrivateText(this.text, {super.key, this.style});

  static const hidden = '•••';

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(hideAmountsProvider)
      ? Text(hidden, style: style, semanticsLabel: 'Valor escondido')
      : Text(text, style: style);
}
