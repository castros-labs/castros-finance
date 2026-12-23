import 'package:castros_contracts/castros_contracts.dart';
import 'package:castros_core/castros_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/doc.dart';
import '../routes.dart';
import '../strings.dart';
import 'async_docs.dart';

IconData accountIcon(FinanceAccountType type) => switch (type) {
  FinanceAccountType.cash => Icons.payments_outlined,
  FinanceAccountType.checking => Icons.account_balance_outlined,
  FinanceAccountType.broker => Icons.candlestick_chart_outlined,
  FinanceAccountType.emergencyFund => Icons.shield_outlined,
  FinanceAccountType.savingsCertificates => Icons.workspace_premium_outlined,
  FinanceAccountType.ppr => Icons.elderly_outlined,
  FinanceAccountType.creditCard => Icons.credit_card,
};

IconData methodIcon(FinancePaymentMethodKind kind) => switch (kind) {
  FinancePaymentMethodKind.cash => Icons.payments_outlined,
  FinancePaymentMethodKind.debitCard => Icons.credit_card_outlined,
  FinancePaymentMethodKind.creditCard => Icons.credit_card,
  FinancePaymentMethodKind.mbway => Icons.phone_android,
  FinancePaymentMethodKind.transfer => Icons.swap_horiz,
  FinancePaymentMethodKind.directDebit => Icons.event_repeat_outlined,
};

Color? accountColor(FinanceAccount account) => switch (account.color) {
  final hex? => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16)),
  null => null,
};

/// An account with its balance; a card also shows the available limit (RF-FIN-31).
class AccountTile extends StatelessWidget {
  const AccountTile(this.account, {super.key, this.trailing, this.opensForm = false});

  final Doc<FinanceAccount> account;
  final Widget? trailing;

  /// A card opens its statements, unless it is being set up.
  final bool opensForm;

  @override
  Widget build(BuildContext context) {
    final value = account.value;
    final scheme = Theme.of(context).colorScheme;
    final detail = switch (value.creditCard) {
      final card? => 'Disponível ${PtFormat.money(card.limitCents + value.balanceCents)}',
      null => [FinanceStrings.accountType(value.type), ?value.institution].join(' · '),
    };
    return ListTile(
      leading: Icon(accountIcon(value.type), color: accountColor(value) ?? scheme.primary),
      title: Row(
        children: [
          Flexible(child: Text(value.name, overflow: TextOverflow.ellipsis)),
          if (account.pending) const PendingIcon(),
        ],
      ),
      subtitle: Text(detail),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            PtFormat.money(value.balanceCents),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: value.balanceCents.isNegative ? scheme.error : null),
          ),
          ?trailing,
        ],
      ),
      onTap: () =>
          context.push(value.creditCard == null || opensForm ? Routes.account(account.id) : Routes.card(account.id)),
    );
  }
}

class MethodTile extends StatelessWidget {
  const MethodTile(this.method, {super.key, required this.account, required this.isDefault, this.trailing});

  final Doc<FinancePaymentMethod> method;
  final FinanceAccount? account;
  final bool isDefault;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final value = method.value;
    final detail = [
      account?.name ?? 'Conta apagada',
      if (account?.archived ?? false) 'conta arquivada',
      if (value.roundUp?.enabled ?? false) 'Round Up',
    ].join(' · ');
    return ListTile(
      leading: Icon(methodIcon(value.kind), color: Theme.of(context).colorScheme.primary),
      title: Row(
        children: [
          Flexible(child: Text(value.name, overflow: TextOverflow.ellipsis)),
          if (method.pending) const PendingIcon(),
        ],
      ),
      subtitle: Text(detail),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDefault) const Chip(label: Text('Pré-definido'), visualDensity: VisualDensity.compact),
          ?trailing,
        ],
      ),
      onTap: () => context.push(Routes.method(method.id)),
    );
  }
}
