import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "Hoje" arrives in R1 (RF-FIN-76); for now a placeholder.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Castro's Finance"),
        actions: [
          IconButton(
            tooltip: CoreStrings.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/definicoes'),
          ),
        ],
      ),
      body: const ComingSoon(
        title: 'Hoje',
        release: 'R1',
        description: 'Contas, movimentos, categorias, cartões de crédito e resumos mensais.',
      ),
    );
  }
}
