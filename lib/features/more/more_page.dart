import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/strings.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String title, String route) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(route),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Mais')),
      body: ListView(
        children: [
          item(Icons.account_balance_wallet_outlined, 'Contas e cartões', Routes.accounts),
          item(Icons.credit_card_outlined, 'Métodos de pagamento', Routes.methods),
          item(Icons.people_outline, 'Terceiros', Routes.thirdParties),
          item(Icons.repeat, FinanceStrings.recurring, Routes.recurring),
          item(Icons.category_outlined, 'Categorias', Routes.categories),
          item(Icons.rule, 'Regras', Routes.rules),
          item(Icons.build_outlined, FinanceStrings.fundingAccounts, Routes.fundingAccounts),
          const Divider(),
          item(Icons.checklist, 'Configuração inicial', Routes.onboarding),
          item(Icons.settings_outlined, CoreStrings.settings, Routes.settings),
        ],
      ),
    );
  }
}
