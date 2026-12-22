import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';

/// "Hoje" arrives later in R1 (RF-FIN-38, 76). For now it only leads to the setup wizard.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final setupPending = settings != null && settings.value.onboardingCompletedAt == null;
    return Scaffold(
      appBar: AppBar(title: const Text("Castro's Finance")),
      body: Column(
        children: [
          if (setupPending)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: ListTile(
                leading: const Icon(Icons.checklist),
                title: const Text('Continuar configuração'),
                subtitle: const Text('Contas, cartões, métodos de pagamento e categorias'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.onboarding),
              ),
            ),
          const Expanded(
            child: ComingSoon(
              title: 'Hoje',
              release: 'R1',
              description: 'Saldos, movimentos do mês e o que precisa da sua atenção.',
            ),
          ),
        ],
      ),
    );
  }
}
