# Warranties, vehicles and alerts

> Requirements: RF-FIN-63…71 · Notifications architecture: [castros-hub seq-notifications](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-notifications.md).

## Warranties

```
expiresOn = addMonths(purchaseDate, warrantyMonths)   (clamped to month end: 2026-08-31 + 6 → 2027-02-28)
status(today):
  Fora        if today > expiresOn
  Falta pouco if expiresOn − today < 90 days
  Dentro      otherwise
```

```mermaid
stateDiagram-v2
  [*] --> Dentro: registered
  Dentro --> FaltaPouco: 90 days before expiry
  FaltaPouco --> Fora: after expiresOn
  Fora --> [*]
  note right of FaltaPouco
    Notification 30 days before expiry
  end note
```

| Field | Notes |
|---|---|
| `warrantyMonths` | 36 by default (EU/PT legal guarantee for goods). Editable per item: e.g. 60 with a store warranty extension, 72 for a manufacturer extension |
| `owner` | Free text ("Eu", "Familiar A", "Familiar B"…). Warranties can belong to family members |
| Invoice | Only when **"Anexar fatura"** is checked: camera or file → compression (images) → upload queue → `Finance/Warranties/{year}/` |
| From an expense | "Tem garantia" in the expense form creates the warranty prefilled and linked |

## Vehicles

| Item | Rule |
|---|---|
| Vehicles | `name`, `owner` (`self` / `other` + free label), optional `plate`. several vehicles (own and of family members) |
| Deadlines | `iuc`, `insurance`, `inspection`, `maintenance` (+ optional km); `recurrenceMonths` (12 by default; inspection intervals vary by vehicle age, so it is editable) |
| Mark as done | `lastDoneOn = today`, `dueDate += recurrence`, optional expense (category "Veículos", own vehicles only), all in one batch |
| Dashboard | Countdown from **90 days**; overdue deadlines in red |

```mermaid
flowchart TD
  A([Deadline due 2026-12-31]) --> B{today ≥ due − 90 d?}
  B -- no --> B1[Hidden from the countdown]
  B -- yes --> C[Countdown card on dashboard and Início]
  C --> D{"Notifications at<br/>−30, −15, −7 days"}
  D --> E{Marked as done?}
  E -- no, past due --> F[Red 'Em atraso' until done]
  E -- yes --> G["lastDoneOn = today<br/>dueDate = due + recurrence<br/>optional expense"]
  G --> A
```

## Alert catalogue

| Kind (`schedule.kind`) | Trigger | Offsets (days before) | Android local text (example) | Web Push (generic) |
|---|---|---|---|---|
| `cardStatement` | Statement with due > 0, of a card that is not archived. Also the open one: the app may not be opened again before the payment | 0 (on the payment day of the card, 09:00) | "Extrato Cartão B: 250,00 € a pagar" | "Tens N alertas pendentes (Finanças)" |
| `pprInterest` | Each month, own PPR plans | 0 (day 28, 09:00) | "PPR: registar juros de novembro" | idem |
| `caCapitalization` | Each CA lot capitalisation date | 0 | "CA lote jan/2026: registar juros" | idem |
| `vehicleIuc` / `vehicleInsurance` / `vehicleInspection` / `vehicleMaintenance` | Vehicle deadline | 30, 15, 7 | "IUC Viatura A vence em 15 dias (31/12)" | idem |
| `warrantyExpiry` | Warranty `expiresOn` | 30 | "Garantia Monitor termina em 30 dias" | idem |
| `recurringPending` | Next due date of each active recurring transaction, up to 62 days ahead. One alert per day, however many there are | 0 (on the due day, 09:00) | "Senhorio A por confirmar" or "2 movimentos recorrentes por confirmar". Tapping opens Pendentes | idem |
| `bridgePending` | Bridge events still pending the day after they arrived. One alert for all of them. It only knows the ones the app has already seen: nothing runs in the background | 0 (09:00 of the next day) | "1 movimento do castro's tech por confirmar". Tapping opens Pendentes | idem |

### Scheduling rules (Android)

1. `AlertScheduler` rebuilds every alert from Firestore (cache) on app start, after onboarding, at midnight and after each write that affects a trigger. It cancels and reschedules **only the diff**, except the first time in each start, which schedules everything again: Android drops the alarms of an app that was forced to stop.
2. Notification IDs are deterministic: a 31-bit hash of `{kind}:{sourceId}:{offset}`.
3. Times are in `Europe/Lisbon` (package `timezone`), at 09:00 local by default. Inexact alarms (`AndroidScheduleMode.inexactAllowWhileIdle`) avoid the Android 12+ exact-alarm permission. Android may deliver them up to an hour late, which is acceptable; one that is late is never cancelled by a rebuild.
4. The app requests `POST_NOTIFICATIONS` (Android 13+) after the owner creates a card or a recurring transaction, not at install. While it is refused, the card page, the list of recurring transactions and Pendentes say so and offer to turn it on.
5. (Arrives with the Web Push of the Hub.) For each alert, the app also writes `notifications/main/schedule/{id}` (`module`, `kind`, `dueAt`, `offsetsDays`; **no text**) for the generic Web Push used by the iOS PWA.
