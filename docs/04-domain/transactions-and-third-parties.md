# Transactions, effects and third parties

> Requirements: RF-FIN-09…20. Physical schema: [`finance/main/transactions`](https://github.com/castros-labs/castros-hub/blob/main/docs/03-data/firestore-schema.md#financemaintransactionstxid). All money is integer cents.

## Transaction types

| Type | Meaning | Required fields (besides the common ones) | Category |
|---|---|---|---|
| `expense` | Money leaves an account for a purchase | `accountId`, `paymentMethodId` (default), `entityId` (recommended) | Engine (expense/activity) |
| `income` | Money enters an account (salary, cashback, refund, sale) | `accountId`, `entityId` (recommended) | Engine (income/activity) |
| `transfer` | Between two own accounts (incl. ATM withdrawal, card payment) | `accountId`, `toAccountId` ≠ `accountId` | System: "Transferência" / "Pagamento de Cartão" |
| `investment` | Cash used to buy (or freed by selling) an investment, a CA lot or a PPR contribution | `accountId`, `direction` (`out` buy / `in` sell), `toAccountId` (CA/PPR) or `tradeId` | System: "Investimento" |
| `settlement` | Money from or to a third party that settles a balance | `accountId`, `direction` (`in` / `out`), `thirdParty.thirdPartyId` | System: "Acerto Terceiros" |

`status: pending` transactions (recurring, bridge) have **no effects** until confirmed.

## Recording rules

- **Date**: never in the future (what is still to come belongs to the recurring items) and never before the opening date of the accounts it moves.
- **Expense**: always has a payment method, and the account comes from the method. Income and transfers ask for the account.
- **Description**: required, 1–120 characters. A transfer comes filled in ("Transferência" or "Levantamento").
- **Category**: optional. Without one the transaction is "Por categorizar" (`categorySource: uncategorized`): it counts in `incomeCents` or `expenseCents`, but not in `byCategory` or `byGroup`. What is still to categorise is the difference between the two.
- **Category kinds**: an expense takes `expense` or `activity`, an income takes `income` or `activity`. The `neutral` ones belong to the app.

## Effects matrix

Let **X** = `amountCents`, **s** = third-party share (`thirdParty.shareCents`, 0 if none), **r** = Round Up cents (0 if none), **M** = `accountingMonth`. "Neutral" means it is added to `summaries/{M}.neutralCents`. The summary never counts it as income or expense.

| Type / case | Account `accountId` | Account `toAccountId` | Summary `summaries/{M}` | Other documents |
|---|---|---|---|---|
| `expense`, category kind `expense` | − (X + r) | — | `expenseCents` += X − s; `byCategory[c]` += X − s; `byGroup[g]` += X − s; neutral += s; `roundUpCents` += r; `investedCents` += r | Third party += s · card statement total += X · entity stats +1 · round-up portfolio contribution += r |
| `expense`, category kind `activity` (Segunda Mão) | − (X + r) | — | `activityOutCents` += X − s (not expense); neutral += s; Round Up as above | As above |
| `expense`, category kind `neutral` (e.g. "castro's tech" from the bridge) | − X | — | neutral += X | Card statement total += X |
| `income`, category kind `income` | + X | — | `incomeCents` += X − s; `byCategory[c]` += X − s; neutral += s | Third party −= s · card statement total −= X (credit) · entity stats +1 |
| `income`, category kind `activity` | + X | — | `activityInCents` += X − s; neutral += s | As above |
| `income`, category kind `neutral` | + X | — | neutral += X | — |
| `transfer` | − X | + X | neutral += X | If `toAccountId` is a card: `paidCents` of each statement in `statementPayments` ([allocation](credit-card-cycle.md#payment-allocation)) |
| `investment` `out` (buy / contribution) | − X | + X (CA / PPR account) or — (trade) | neutral += X; `investedCents` += X | Trade, CA lot or PPR plan `investedCents` += X |
| `investment` `in` (sell) | + X | — | neutral += X; `investedCents` −= X | Trade (realised gain computed on holdings) |
| `settlement` `in` | + X | — | neutral += X | Third party −= X |
| `settlement` `out` | − X | — | neutral += X | Third party += X |

**By day:** what a row adds to `incomeCents`, `expenseCents` or the activities is also added to `incomeByDay[DD]`, `expenseByDay[DD]` or `activityByDay[DD]` (net) of the same summary. `DD` is the day of `transactionDate`, or `01` when the transaction was made before month `M` (card purchases). These maps only serve the comparison with [the same day last month](net-worth-and-dashboards.md#comparison-with-last-month).

All rows also do `summaries/{M}.txCount += 1`. Every update uses `FieldValue.increment`, so the batch is commutative and safe offline (RNF-07).

**Example (RF-FIN-15):** an expense of 40,00 € at Hipermercado A, 50/50 with Familiar A, paid by Multibanco. Multibanco goes down by 40,00 €, `expenseCents` up by 20,00 €, `neutralCents` up by 20,00 €, and Familiar A's balance up by 20,00 € (he owes 20,00 €).

## Entities (merchants)

> Requirements: RF-FIN-11, 80, 84…87 · Gherkin: FAT-06, FAT-08, ENT-01…04.

An entity is the merchant (or employer, broker…) as the owner wants to see it in lists and reports. The goal is **one name per company**.

| Field | Rule |
|---|---|
| `name` | Display name chosen by the owner. Receipts never overwrite it |
| `normalizedName` | NFD, no accents, lower case, single spaces. Used for search and for the "Nome parecido" filter |
| `legalName` | Optional. Filled with the name printed on the first receipt that created the entity; editable |
| `nifs` | Issuer NIFs. **The NIF is the identity**: a receipt with a known NIF always lands on that entity. A brand with several shops can hold several NIFs; a NIF belongs to one entity only |
| `defaultPaymentMethodId`, `notes` | Editable in the ficha |

**Matching order when recording** (app and Hub): NIF read from a receipt → `normalizedName` of the name typed or read → new entity (confirmed by the owner). While typing, the app says that the name is new and that it is created with **Guardar**.

A new entity is created in the same batch as its first transaction. If two devices create the same name offline, both exist until they are merged; the latest used is the one chosen. The **description is optional when there is an entity**: the name of the entity is stored in it.

**Ficha do comerciante (Hub):**

- **Add a NIF**: check digit validated ([receipt-scan](receipt-scan.md#nif-check-digit)). If another entity already has it, the owner chooses **Mover** (the NIF changes entity; past transactions stay where they are) or **Fundir**.
- **Rename**: updates `name` and `normalizedName`, the recurring templates in the same transaction, and then the denormalised `entityName` of every transaction of the entity, in batches of ≤ 500 writes with a progress bar. A `description` equal to the old name changes too, because that is what the app stores when it is left empty; one that the owner wrote stays. A name that already exists elsewhere proposes **Fundir**. Summaries are not touched (they are keyed by category, not by entity).
- **Merge** (source → target): transactions get the target's `entityId` and `entityName` (and the description, as in a rename); `categoryStats` are added; `nifs` are united; the source's `entityKeyword` and `entityType` rules are re-pointed to the target (duplicates keep the target's rule); recurring templates are re-pointed too, or the app would go on creating months for the source; the legal name and the payment method fill what the target does not have, and the notes are joined when they fit (the summary says so when they do not); the source gets `deletedAt` and keeps `mergingInto`, which says where it went; one `audit/` entry records the merge. There is no way back.
- **Similar names** ("Nome parecido"): equal after normalising, without punctuation, or one inside the other by whole words. "Loja A" and "LOJA A SA" are similar; "Bar A" and "Barbearia A" are not.

**When something stops or arrives late:**

| Case | What happens |
|---|---|
| The page closes in the middle of a rename | The ficha says how many transactions still have another name, with "Atualizar" |
| The page closes in the middle of a merge | It goes on the next time Entidades is opened in any browser |
| A phone that was offline records on the source after the merge | The next time Entidades is opened, the transaction, its use and its NIF go to the target |
| A phone that was offline records with the old name after a rename | Same as an interrupted rename |
| Two browsers run the same merge | Every batch reads both entities in its transaction, so the second one starts again and nothing counts twice |

Every batch of a merge also checks on the server that the merge was asked for: an old local copy must never start one. The ficha needs a connection to edit, because only the server knows whether a name or a NIF is taken.

## Third parties

> Requirements: RF-FIN-15…17 · Gherkin: TER-01…08 · Vector: [`finance-third-party-share.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/test-vectors/finance-third-party-share.json).

```mermaid
flowchart LR
  A["Expense 40,00 € · Familiar A 100%"] -->|"Familiar A += 40,00"| P(("Familiar A balance"))
  B["Expense 40,00 € · Familiar A 50/50"] -->|"Familiar A += 20,00"| P
  C["Settlement in 60,00 €<br/>(Familiar A pays me back)"] -->|"Familiar A −= 60,00"| P
  D["Settlement in 850,00 €<br/>(Familiar A advances money)"] -->|"Familiar A −= 850,00"| P
  P --> E{"balance"}
  E -->|"> 0"| F["Familiar A owes me"]
  E -->|"< 0"| G["I owe Familiar A /<br/>credit in his favour"]
```

- **Percentage**: `sharePct` ∈ {100 (default), 50, any 1–100}. `shareCents = round_half_even(X × sharePct / 100)`. When X changes, the part is calculated again.
- **Euros**: `fixed: true` and `shareCents` as typed, with 0 < `shareCents` ≤ X. When X changes, the part stays; if it is then more than X, the change is refused. `sharePct` is only the nearest percentage (1–100).
- One third party per transaction. The app and the Hub show both parts before saving.
- The owner's own part (X − s) is what counts as personal expense or income.
- **Balance** = opening balance + parts of expenses − parts of incomes − settlements `in` + settlements `out`. It can be rebuilt from the transactions (integrity test, RF-FIN-17).
- **Opening balance**: what was to settle before the first transaction. Correcting it moves the balance by the difference.
- **Settlement**: always 100% of its amount, and the person never changes (delete it and record another). It starts with what is left to settle and may go over it: the excess is credit. Its account is never a credit card, for the same reason as a transfer out of one.
- **Name**: unique by `normalizeText`, archived people included. The description of a settlement ("Acerto com Familiar A") keeps the name of that day.
- **Archive** only with a zero balance, so that no debt is hidden. If an edit of an old transaction brings a balance back, the person returns to the main list. **Delete** only someone without transactions, deleted ones included; it needs a connection. The Hub needs one for every change to a person.
- **Known limit**: an expense of the owner paid by the other person is not recorded, because no account of the owner moves. When the owner pays them back, that is an expense of its own, not a settlement.

## Recurring items (pending)

```mermaid
flowchart TD
  A([App or Hub opens, or midnight]) --> B[Load active templates]
  B --> R{"Account, method, person<br/>and category available?"}
  R -- no --> R1["'Por rever': nothing is created,<br/>the months wait"]
  R -- yes --> C{"nextDueDate ≤ today<br/>(and ≤ endMonth)?"}
  C -- yes --> E["One write per template, with every month m due:<br/>create transactions/rec-{templateId}-{m} (pending)<br/>receipt writes/rec-{templateId}-{m}<br/>lastGeneratedMonth and nextDueDate after the last one"]
  E -- "refused: the server has some m" --> E2["nextDueDate moves past the months<br/>that have a receipt"]
  E2 --> C
  E --> G
  C -- no --> G([Show pending list on Início])
  G --> H{Owner action}
  H -- Confirmar --> I["Batch: status confirmed + all effects<br/>(amount/date editable)"]
  H -- Saltar --> J["status: skipped (kept for history, no effects)"]
  H -- Parar --> K[template.active = false]
```

Calculations (`RecurringRules`): shared vector [`finance-recurring.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/test-vectors/finance-recurring.json).

| Case | Rule |
|---|---|
| First time | The next chosen day, counting from today; from a transaction ("Repetir todos os meses"), never the month of that transaction. No month in the past is created |
| Amount | Fixed: confirmed in 1 tap; changing one month does not change the others. "O valor varia": Confirmar opens the transaction first, and the confirmed amount becomes the suggestion of the next months, pending ones included |
| Date when confirming | The due day, not the day of the tap. It can be changed |
| Last month | "Termina em" is optional. The template shows how many are left ("faltam 5") and stops by itself after the last one |
| Effects | Statement, card payment, Round Up, accounting month and part of the third party are calculated when it is confirmed, with the conditions of that moment |
| Category | A template without one gets it from the rules and the history when each month is created |
| Merchant | A name that does not exist yet is created with the first confirmed transaction |
| Change the template | Only the months that follow. What was created stays as it is |
| Stop and start again | Starts at the next day; the months in which it was stopped are not created. After the last month it needs a later "Termina em" |
| Delete the template | Its transactions stay, the pending ones too |
| Something it uses was archived or deleted | "Por rever": no month is created until the owner chooses another. The months wait and are created then |
| Where they show | Movimentos has only confirmed ones. Skipped ones stay in the history of the template, from where they can go back to pending |
| Not covered | Settlements (they depend on the balance) and investments (R4, RF-FIN-55) |

**Who creates the months:** the app and the Hub, with the same ids, so it does not matter which one comes first.

| | App | Hub |
|---|---|---|
| When | On opening and at midnight, also offline | On opening and when the day changes, only online, signed in and unlocked |
| How | One batch per template. If the server already has one of the months it refuses the batch, and the app skips past them | One server transaction per template: it reads the template, what it uses and the receipts, and creates only the months that are missing |
| Offline | The months are created on the phone and sent later | Nothing is written; "Hoje" shows what is due |

**Never twice:** each month has a fixed [write receipt](../05-architecture.md#ledger-writer) that the server accepts only once. A second device that creates the same month is refused as a whole, so it never puts a confirmed transaction back to pending.

**Confirmed on two devices:** each confirmation writes the next [version](../05-architecture.md#ledger-writer) of the transaction, so the server accepts the first one and refuses the second one whole. The owner is told, and it counts once.

## Money of the repairs

Events of castro's tech (RF-FIN-72, 73). Reference results: `finance-bridge.json`. Flow: [seq-bridge.md](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-bridge.md).

| Rule | Detail |
|---|---|
| Transaction | `in` → `income`, `out` → `expense`, with the date and description of the event, category `castrosTech` (neutral), `categorySource: manual`. Never Round Up, entity, payment method or third party |
| Id | `bridge-{eventId}`: one event is one transaction on every device |
| Account | The one of `fundingKeyMap[fundingKey]`. Missing, archived or deleted: the owner chooses, and "Usar sempre esta conta" keeps the choice (on by default only when the key has none) |
| Reversal | Always the account where the original transaction is **now**, even if archived. If the original was ignored, the item says so and the account comes from the map |
| Card | Statement and `accountingMonth` as in any purchase |
| Date | The same limits as any transaction. Before the opening date of the account it is refused: the opening balance already includes that money |
| Confirm, ignore | Only with a connection, in a server transaction. If the kind, direction, amount, date, funding key or original changed since the owner saw it, nothing is written |
| "Mudar conta" | The only change afterwards. Moves balances, month and statements like any edit, with the [version](../05-architecture.md#ledger-writer) that protects edits on two devices. It also works without a connection |
| "Desfazer" | None: the rules never let an answered event go back |

## Edit and delete

| Operation | Implementation |
|---|---|
| Edit | The type never changes: another type is another transaction. One batch: `apply(old, −1)` followed by `apply(new, +1)` through the [Ledger Writer](../05-architecture.md#ledger-writer). This handles changes of account, month, statement, category, third party or Round Up |
| Delete | `deletedAt = now` + `apply(old, −1)` + `audit/` entry, with "Desfazer" for 10 s (re-apply). Undoing clears `deletedAt` and writes a second `audit/` entry, with action `restore` |
| Bridge-originated | Never deleted here, and only the **account** can change ([below](#money-of-the-repairs)). Amount and date are corrected in castro's tech, which sends a reversal event and a new one |
| Pending | Free edit or delete (no effects to reverse) |

An edit only recalculates what depends on the fields that changed:

- `statementPayments`: when the amount or the card that is paid changes ([allocation](credit-card-cycle.md#payment-allocation)).
- `accountingMonth` and `statementId`: when the date or the account changes. New closing or payment days of a card never move what is already recorded.
- `accountId` of an expense: when the payment method changes. A method that now points to another account does not move the expenses it already paid.
- `roundUp`: when the amount, the method or "Sem Round Up" changes.
- `thirdParty.shareCents`: when the person, the way of sharing or the amount changes. A part in euros ignores the amount.

A reversal always uses the values stored in the transaction, never a new calculation. The shared vector [`finance-effects.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/test-vectors/finance-effects.json) holds every row of the matrix.
