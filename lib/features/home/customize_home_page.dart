import 'package:castros_core/castros_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../domain/home/home_card.dart';

/// Order and visibility of the cards of the home screen (RF-HUB-43).
class CustomizeHomePage extends ConsumerWidget {
  const CustomizeHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => HomeLayoutPage(
    title: FinanceStrings.customizeHome,
    slots: ref.watch(homeLayoutProvider),
    nameOf: (card) => switch (card) {
      HomeCard.balances => 'Saldos',
      HomeCard.month => 'Este mês',
      HomeCard.roundUp => 'Round Up',
    },
    onChanged: ref.read(homeRepositoryProvider).saveLayout,
    hint: 'O cartão Round Up só aparece se o usar.',
  );
}
