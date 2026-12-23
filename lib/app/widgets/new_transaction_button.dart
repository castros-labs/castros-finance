import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../routes.dart';

/// "＋" of Início and Movimentos (docs/06-screens.md).
class NewTransactionButton extends StatelessWidget {
  const NewTransactionButton({super.key});

  @override
  Widget build(BuildContext context) => FloatingActionButton(
    // Two tabs of the same shell have it: without a tag of their own they would clash.
    heroTag: null,
    tooltip: 'Novo movimento',
    onPressed: () => context.push(Routes.newTransaction),
    child: const Icon(Icons.add),
  );
}
