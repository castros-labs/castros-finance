import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../app/widgets/account_sheet.dart';
import '../../domain/bridge/bridge_rules.dart';

/// The account of each place where castro's tech puts money or takes it from (RF-FIN-73).
class FundingAccountsPage extends ConsumerWidget {
  const FundingAccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value;
    final waiting = ref.watch(bridgeEventsProvider).value?.docs ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text(FinanceStrings.fundingAccounts)),
      body: AsyncDocs(
        value: ref.watch(settingsProvider),
        builder: (context, settings) {
          if (accounts == null) return const Center(child: CircularProgressIndicator());
          final map = settings.value.fundingKeyMap ?? const {};
          final keys = {
            ...BridgeRules.defaultFundingKeys,
            ...[...map.keys, for (final event in waiting) event.value.fundingKey]..sort(),
          };
          return ListView(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Em que conta entra, ou de que conta sai, o dinheiro de cada origem do castro\'s tech. '
                  'O que já confirmou não muda.',
                ),
              ),
              for (final key in keys)
                Builder(
                  builder: (context) {
                    final account = accounts.find(map[key])?.value;
                    final isUsable = account != null && !account.archived;
                    return ListTile(
                      leading: const Icon(Icons.build_outlined),
                      title: Text(FinanceStrings.fundingKey(key)),
                      subtitle: Text(
                        isUsable
                            ? account.name
                            : map[key] == null
                            ? 'Por escolher: a app pergunta ao confirmar.'
                            : 'A conta foi arquivada ou apagada. Escolha outra.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final picked = await showAccountSheet(
                          context,
                          title: 'Conta para «${FinanceStrings.fundingKey(key)}»',
                          accounts: accounts,
                          action: FinanceStrings.save,
                          selected: map[key],
                        );
                        if (picked != null) ref.read(setupActionsProvider).setFundingAccount(key, picked.id);
                      },
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
