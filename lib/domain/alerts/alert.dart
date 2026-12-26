import 'package:castros_contracts/castros_contracts.dart';

import '../home/attention.dart';

/// Kinds of the alert catalogue (docs/04-domain/warranties-vehicles-alerts.md). The others arrive
/// with their modules.
enum AlertKind { cardStatement, recurringPending, bridgePending }

/// What a tap opens: [id] is the card of a statement; the pending transactions have a page of their own.
typedef AlertTarget = ({AlertKind kind, String id});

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

  /// See [AlertTarget].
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
  Iterable<CardBills> cards, {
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

/// One reminder with everything that came from castro's tech, the day after it arrived. What nobody
/// answered by then has it the day after the app was last open. [arrivedOn] has a date per event.
List<Alert> bridgeAlerts(
  Iterable<LisbonDate> arrivedOn, {
  required LisbonDate today,
  required String Function(int count) titleOf,
}) {
  if (arrivedOn.isEmpty) return const [];
  final tomorrow = today.addDays(1);
  final date = arrivedOn
      .map((day) => day.addDays(1))
      .map((day) => day.isBefore(today) ? tomorrow : day)
      .reduce((a, b) => b.isBefore(a) ? b : a);
  return [
    Alert(
      kind: AlertKind.bridgePending,
      sourceId: 'inbox',
      targetId: 'inbox',
      date: date,
      title: titleOf(arrivedOn.length),
      body: 'Toque para confirmar ou ignorar.',
    ),
  ];
}

/// One reminder a day with everything recurring to confirm on that day (RF-FIN-18, 71). The next
/// months have theirs too: the app may stay closed until then.
List<Alert> recurringAlerts(Iterable<({LisbonDate date, String name})> occurrences, {required LisbonDate today}) {
  final names = <LisbonDate, List<String>>{};
  for (final (:date, :name) in occurrences) {
    if (!date.isBefore(today)) names.putIfAbsent(date, () => []).add(name);
  }
  return [
    for (final MapEntry(key: date, value: names) in names.entries)
      Alert(
        kind: AlertKind.recurringPending,
        sourceId: '$date',
        targetId: '$date',
        date: date,
        title: names.length == 1
            ? '${names.single} por confirmar'
            : '${names.length} movimentos recorrentes por confirmar',
        body: names.length == 1 ? 'Toque para confirmar ou saltar este mês.' : '${names.join(', ')}.',
      ),
  ];
}
