import 'package:material_ui/material_ui.dart';

/// Icon keys of `categories/{id}.icon`, with the text a screen reader says. The seed uses these keys;
/// the Hub maps the same ones.
const categoryIcons = <String, (IconData, String)>{
  'cart': (Icons.shopping_cart_outlined, 'Carrinho'),
  'car': (Icons.directions_car_outlined, 'Carro'),
  'home': (Icons.home_outlined, 'Casa'),
  'school': (Icons.school_outlined, 'Escola'),
  'health': (Icons.favorite_outline, 'Saúde'),
  'subscriptions': (Icons.subscriptions_outlined, 'Subscrições'),
  'restaurant': (Icons.restaurant_outlined, 'Restaurante'),
  'shoppingBag': (Icons.shopping_bag_outlined, 'Compras'),
  'devices': (Icons.devices_outlined, 'Tecnologia'),
  'games': (Icons.sports_esports_outlined, 'Jogos'),
  'personalCare': (Icons.spa_outlined, 'Cuidados'),
  'pets': (Icons.pets_outlined, 'Animais'),
  'gift': (Icons.card_giftcard_outlined, 'Prenda'),
  'secondHand': (Icons.recycling_outlined, 'Segunda mão'),
  'salary': (Icons.work_outline, 'Trabalho'),
  'percent': (Icons.percent, 'Percentagem'),
  'refund': (Icons.undo, 'Devolução'),
  'giftReceived': (Icons.redeem_outlined, 'Prenda recebida'),
  'transfer': (Icons.swap_horiz, 'Transferência'),
  'creditCard': (Icons.credit_card, 'Cartão'),
  'investment': (Icons.trending_up, 'Investimento'),
  'people': (Icons.people_outline, 'Pessoas'),
  'repair': (Icons.build_outlined, 'Reparação'),
  'travel': (Icons.flight_outlined, 'Viagem'),
  'children': (Icons.child_care_outlined, 'Crianças'),
  'label': (Icons.label_outline, 'Etiqueta'),
};

IconData categoryIcon(String key) => categoryIcons[key]?.$1 ?? Icons.label_outline;
