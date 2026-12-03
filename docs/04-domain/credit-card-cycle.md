# Credit card cycle (closing on the 15th, payment on the 16th)

> Requirements: RF-FIN-28…34 · Gherkin: CC-01…11 · Vectors: `finance-accounting-month.json`.

## The rule

The statement covers purchases from the **16th of the previous month to the 15th** of the current month. It is paid (in advance) from the **16th**. Every purchase counts in the month of the **statement payment**, and `transactionDate` keeps the real date.

```
closingMonth(d)    = month(d)          if day(d) ≤ closingDay
                   = month(d) + 1      otherwise
accountingMonth(d) = closingMonth(d)       if paymentDay > closingDay   (15 → 16: same month)
                   = closingMonth(d) + 1   otherwise                      (e.g. closing 20, paying on the 5th)
statementId        = {accountId}_{closingMonth}
period(closingMonth) = [ (closingDay + 1) of previous month , closingDay of closingMonth ]   (clamped to month length)
```

Non-card accounts use `accountingMonth = month(transactionDate)`.

### Examples (from the vectors)

| Transaction date | Card | `accountingMonth` | Why |
|---|---|---|---|
| 2026-01-15 | 15 / 16 | **2026-01** | Last day of the cycle |
| 2026-01-16 | 15 / 16 | **2026-02** | First day of the next cycle |
| 2025-12-18 | 15 / 16 | **2026-01** | December purchase paid on 16 January |
| 2026-12-31 | 15 / 16 | **2027-01** | Year rollover |
| 2026-02-28 | 15 / 16 | **2026-03** | After the 15th |
| 2026-01-16 | (not a card) | 2026-01 | Calendar month |
| 2026-03-21 | 20 / 5 | **2026-05** | Closes in April, paid on 5 May |
| 2026-03-20 | 20 / 5 | **2026-04** | Closes in March, paid on 5 April |

Statement periods: `2026-01` = 2025-12-16 → 2026-01-15 · `2026-03` = 2026-02-16 → 2026-03-15 · `2027-01` = 2026-12-16 → 2027-01-15.

## Statement lifecycle

```mermaid
stateDiagram-v2
  [*] --> open: first transaction in the period<br/>(or created ahead for advances)
  open --> open: purchases (+), credits (−), advances (paid +)
  open --> closed: today > periodEnd (checked on app/Hub open)
  open --> paid: today > periodEnd and paid ≥ net total
  closed --> paid: payment brings paid ≥ net total
  closed --> closed: partial payment / late credit
  paid --> closed: edit or new purchase dated in the period makes net > paid
  paid --> [*]
  note right of closed
    Day-16 reminder only while
    status = closed and due > 0
  end note
```

`net total = Σ expenses − Σ credits (cashback, refunds, fee reversals)` of the statement. `due = net total − paid`.

## Payment allocation

A payment or advance is a `transfer` to the card account. It is allocated as follows:

```mermaid
flowchart TD
  A([Transfer X to card]) --> B["card.balanceCents += X"]
  B --> C[Load card statements with due > 0<br/>ordered by closingMonth ascending]
  C --> D{Any statement left<br/>and X > 0?}
  D -- yes --> E["pay = min(X, due)<br/>statement.paidCents += pay<br/>X −= pay"]
  E --> F{statement due = 0 and<br/>status = closed?}
  F -- yes --> G[status = paid]
  F -- no --> D
  G --> D
  D -- no --> H{X > 0 ?}
  H -- yes --> I["Credit on the open statement:<br/>open.paidCents += X"]
  H -- no --> J([Done])
  I --> J
```

Allocation reads the statements already in the local cache (offline-safe). If two devices allocate offline at the same time, the totals stay correct (increments), and the status is recomputed at the next open.

## Day-to-day examples

| Situation | Effect |
|---|---|
| Purchase 43,74 € on 2026-01-10 | Card balance −43,74 €; `CartaoB_2026-01.totalCents` += 4374; `summaries/2026-01.expenseCents` += 4374 |
| Purchase 6,20 € on 2026-01-20 | Goes to `CartaoB_2026-02` and `summaries/2026-02` |
| Cashback 10,00 € (Cartão A) on 2026-01-16 | Income "Cashback & Juros" in `2026-02`; `CartaoA_2026-02` net total −10,00 € |
| Advance 200,00 € on 2026-01-25 | Transfer Multibanco → card. Allocated to the oldest statement with debt; neutral |
| Payment on the 16th of the full statement | Transfer; statement `closed → paid`; reminder disappears |
| Available limit | `limitCents + balanceCents` (e.g. 1 000,00 € − 250,00 € = **750,00 €**). Warning above 80% usage |

## Weekends and holidays

Payments are initiated manually, so the owner pays on the next business day. The app shows the reminder on the 16th and keeps the statement in "Pendentes" until it is paid. There is no automatic penalty logic.
