# Credit card cycle (closing on the 15th, payment on the 16th)

> Requirements: RF-FIN-28…34 · Gherkin: CC-01…15 · Vectors: `finance-accounting-month.json`, `finance-card-statements.json`.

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
  open --> paid: today > periodEnd and due = 0
  closed --> paid: payment or credit brings due to 0
  closed --> closed: partial payment / late credit
  paid --> closed: edit, deleted payment or new purchase makes due > 0
  paid --> [*]
  note right of closed
    Reminder on the payment day
    only while due > 0
  end note
```

### What is due

`net total = Σ expenses − Σ credits (cashback, refunds, fee reversals)` of the statement, plus the [opening debt](#opening-debt) if it is in it. `left = net total − paid`.

The statements of a card are settled together, from the oldest to the newest, so that their dues always match the debt of the card:

1. `due = max(left, 0)`. A statement with `left < 0` has a surplus: the part that came from payments is an **excess payment**, the rest is **credit** (a refund or a cashback bigger than the purchases).
2. **Credit** lowers only the dues of **newer** statements. A cashback in February never pays January.
3. The **excess payments** then lower the oldest dues of any statement. A purchase that moves to an older statement after it was paid stays paid.
4. What nobody needs is money in the owner's favour.

`Σ due − credit left = Σ (net total − paid) = −balance of the card`.

### Status

The status is **calculated** from today and the due: `open` while today ≤ `periodEnd`, then `paid` (due = 0) or `closed` (due > 0). The screens and reminders always use the calculated one, also when midnight passes with the app open. When the stored `status` is behind, the app updates it, with `closedAt` and `paidAt`, for the Hub to read.

### Opening debt

The debt a card already had on its opening date is part of the statement that is **open on that date**. `creditCard.openingStatementId` keeps which one:

| Change in the card | Effect |
|---|---|
| New card with 250,00 € of debt, opened on 2026-12-23 (15 / 16) | `{card}_2027-01.totalCents` += 25000 |
| Opening debt corrected | The difference goes to the same statement |
| Opening date corrected | The debt moves to the statement of the new date |
| Only the closing or payment day | The debt stays where it is, like the purchases |
| Debt set to 0 | Leaves the statement; `openingStatementId` is removed |

A card saved before this rule existed has no `openingStatementId`: its page asks the owner to save it once.

## Payment allocation

A payment or advance is a `transfer` **to** the card account, with the category "Pagamento de Cartão". A transfer **from** a card (a cash advance) is refused. The payment is allocated as follows:

```mermaid
flowchart TD
  A([Transfer X to card]) --> B["card.balanceCents += X"]
  B --> C[Statements of the card with due > 0<br/>ordered by closingMonth ascending]
  C --> D{Any statement left<br/>and X > 0?}
  D -- yes --> E["pay = min(X, due)<br/>statement.paidCents += pay<br/>X −= pay"]
  E --> D
  D -- no --> H{X > 0 ?}
  H -- yes --> I["Credit on the statement open today:<br/>open.paidCents += X"]
  H -- no --> J["Transaction keeps<br/>statementPayments = {statementId: cents}"]
  I --> J
```

- `statementPayments` is what makes the payment reversible: deleting it, or undoing, takes back exactly those amounts.
- **Editing** the amount or the card takes the old allocation out and makes a new one. Changing only the date, the account it came from, the description or the notes keeps it.
- The form shows where the money goes before saving ("Para que extratos vai").
- Allocation reads the statements already in the local cache (offline-safe). If two devices allocate offline at the same time, the totals stay correct (increments), and so do the dues: they are settled together.

## Day-to-day examples

| Situation | Effect |
|---|---|
| Purchase 43,74 € on 2026-01-10 | Card balance −43,74 €; `CartaoB_2026-01.totalCents` += 4374; `summaries/2026-01.expenseCents` += 4374 |
| Purchase 6,20 € on 2026-01-20 | Goes to `CartaoB_2026-02` and `summaries/2026-02` |
| Cashback 10,00 € (Cartão A) on 2026-01-16 | Income "Cashback & Juros" in `2026-02`; `CartaoA_2026-02` net total −10,00 € |
| Advance 200,00 € on 2026-01-25 | Transfer Multibanco → card. Allocated to the oldest statement with debt; neutral |
| Payment on the 16th of the full statement | Transfer; statement `closed → paid`; the notice and the reminder disappear |
| Available limit | `limitCents + balanceCents` (e.g. 1 000,00 € − 250,00 € = **750,00 €**). Warning above 80% usage |

## Weekends and holidays

Payments are initiated manually, so the owner pays on the next business day. The app shows the reminder on the payment day of the card and keeps the statement on Início ("Por pagar") until it is paid. There is no automatic penalty logic.
