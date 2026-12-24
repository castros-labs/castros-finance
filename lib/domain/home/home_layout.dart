import 'package:castros_contracts/castros_contracts.dart';

/// Cards of the home screen that can be moved and hidden, in their first order. "Atenção" is not
/// one of them: it is always there, at the top (RF-HUB-43). The names are stored.
enum HomeCard { balances, month, roundUp }

typedef HomeSlot = ({HomeCard card, bool visible});

abstract final class HomeLayout {
  /// Every card once, in the stored order. One that did not exist when it was stored goes last.
  static List<HomeSlot> resolve(DashboardLayout? stored) {
    final byName = HomeCard.values.asNameMap();
    final order = {for (final name in stored?.order ?? const <String>[]) ?byName[name], ...HomeCard.values};
    final hidden = {...?stored?.hiddenCards};
    return [for (final card in order) (card: card, visible: !hidden.contains(card.name))];
  }

  static DashboardLayout store(List<HomeSlot> slots) => DashboardLayout(
    order: [for (final slot in slots) slot.card.name],
    hiddenCards: [
      for (final slot in slots)
        if (!slot.visible) slot.card.name,
    ],
  );
}
