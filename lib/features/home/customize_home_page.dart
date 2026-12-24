import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/strings.dart';
import '../../domain/home/home_layout.dart';

/// Order and visibility of the cards of the home screen. Every change is saved at once (RF-HUB-43).
class CustomizeHomePage extends ConsumerWidget {
  const CustomizeHomePage({super.key});

  static String _name(HomeCard card) => switch (card) {
    HomeCard.balances => 'Saldos',
    HomeCard.month => 'Este mês',
    HomeCard.roundUp => 'Round Up',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = ref.watch(homeLayoutProvider);
    void save(List<HomeSlot> slots) => ref.read(homeRepositoryProvider).saveLayout(HomeLayout.store(slots));
    return Scaffold(
      appBar: AppBar(title: const Text(FinanceStrings.customizeHome)),
      body: ReorderableListView(
        header: const ListTile(
          leading: Icon(Icons.notifications_active_outlined),
          title: Text('Atenção'),
          subtitle: Text('Sempre visível, no topo'),
        ),
        footer: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Arraste para mudar a ordem. O cartão Round Up só aparece se o usar.'),
        ),
        buildDefaultDragHandles: false,
        onReorderItem: (from, to) {
          final moved = [...slots];
          moved.insert(to, moved.removeAt(from));
          save(moved);
        },
        children: [
          for (final (index, slot) in slots.indexed)
            SwitchListTile(
              key: ValueKey(slot.card),
              secondary: ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Icon(Icons.drag_handle, semanticLabel: 'Arrastar'),
                ),
              ),
              title: Text(_name(slot.card)),
              value: slot.visible,
              onChanged: (visible) => save([
                for (final other in slots) other.card == slot.card ? (card: slot.card, visible: visible) : other,
              ]),
            ),
        ],
      ),
    );
  }
}
