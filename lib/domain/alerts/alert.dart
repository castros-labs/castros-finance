import 'package:castros_contracts/castros_contracts.dart';

import '../ledger/statements.dart';

/// Kinds of the alert catalogue (docs/04-domain/warranties-vehicles-alerts.md). The others arrive
/// with their modules.
enum AlertKind { cardStatement }

/// Something to remember on [date], at 09:00 in Lisbon.
final class Alert {
  const Alert({
    required this.kind,
    required this.sourceId,
    required this.targetId,
    required this.date,
    required this.title,
    required this.body,
  });

  final AlertKind kind;
  final String sourceId;

  /// What a tap opens: the card of a statement.
  final String targetId;
  final LisbonDate date;
  final String title;
  final String body;

  /// Always the same for the same reminder: 31-bit FNV-1a of `{kind}:{sourceId}:{offset}`.
  int get id {
    var hash = 0x811c9dc5;
    for (final unit in '${kind.name}:$sourceId:0'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }
}

/// One reminder per statement with something to pay, on the payment day of its card (RF-FIN-33). The
/// statement in progress has one too: the app may not be opened again before that day.
List<Alert> cardAlerts(
  Iterable<({String accountId, String name, List<CardBill> bills})> cards, {
  required LisbonDate today,
  required String Function(Money amount) formatMoney,
  required String Function(LisbonDate date) formatDate,
}) => [
  for (final card in cards)
    for (final bill in card.bills)
      if (bill.due.isPositive && !bill.paymentDate.isBefore(today))
        Alert(
          kind: AlertKind.cardStatement,
          sourceId: bill.id,
          targetId: card.accountId,
          date: bill.paymentDate,
          title: 'Extrato ${card.name}: ${formatMoney(bill.due)} a pagar',
          body: 'Fechou a ${formatDate(bill.statement.periodEnd)}. Toque para ver o cartão.',
        ),
];
