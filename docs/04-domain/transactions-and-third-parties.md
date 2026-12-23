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
| `expense`, category kind `neutral` (e.g. "Castro's Tech" from the bridge) | − X | — | neutral += X | Card statement total += X |
| `income`, category kind `income` | + X | — | `incomeCents` += X − s; `byCategory[c]` += X − s; neutral += s | Third party −= s · card statement total −= X (credit) · entity stats +1 |
| `income`, category kind `activity` | + X | — | `activityInCents` += X − s; neutral += s | As above |
| `income`, category kind `neutral` | + X | — | neutral += X | — |
| `transfer` | − X | + X | neutral += X | If `toAccountId` is a card: `paidCents` of each statement in `statementPayments` ([allocation](credit-card-cycle.md#payment-allocation)) |
| `investment` `out` (buy / contribution) | − X | + X (CA / PPR account) or — (trade) | neutral += X; `investedCents` += X | Trade, CA lot or PPR plan `investedCents` += X |
| `investment` `in` (sell) | + X | — | neutral += X; `investedCents` −= X | Trade (realised gain computed on holdings) |
| `settlement` `in` | + X | — | neutral += X | Third party −= X |
| `settlement` `out` | − X | — | neutral += X | Third party += X |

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

A new entity is created in the same batch as its first transaction. If two devices create the same name offline, both exist until they are merged; the latest used is the one chosen. The **description is optional when there is an entity**: the name of the entity is stored in it. Until the Hub has the ficha (RF-FIN-84…87), a wrong name is corrected by changing the entity of the transaction.

**Ficha do comerciante (Hub):**

- **Add a NIF**: check digit validated ([receipt-scan](receipt-scan.md#nif-check-digit)). If another entity already has it, the owner chooses **Mover** (the NIF changes entity; past transactions stay where they are) or **Fundir**.
- **Rename**: updates `name`, `normalizedName` and the denormalised `entityName` of every transaction of the entity, in batches of ≤ 500 writes with a progress bar. A name that already exists elsewhere proposes **Fundir**. Summaries are not touched (they are keyed by category, not by entity).
- **Merge** (source → target): transactions get the target's `entityId` and `entityName`; `categoryStats` are added; `nifs` are united; the source's `entityKeyword` and `entityType` rules are re-pointed to the target (duplicates keep the target's rule); the source gets `deletedAt`; one `audit/` entry records the merge. Batches of ≤ 500 writes; the merge resumes if the page is closed halfway (the source keeps `mergingInto` until done).

## Third parties

> Requirements: RF-FIN-15…17 · Gherkin: TER-01…07 · Vector: [`finance-third-party-share.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/test-vectors/finance-third-party-share.json).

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
- One third party per transaction. The app shows both parts before saving.
- The owner's own part (X − s) is what counts as personal expense or income.
- **Balance** = opening balance + parts of expenses − parts of incomes − settlements `in` + settlements `out`. It can be rebuilt from the transactions (integrity test, RF-FIN-17).
- **Opening balance**: what was to settle before the first transaction. Correcting it moves the balance by the difference.
- **Settlement**: always 100% of its amount, and the person never changes (delete it and record another). It starts with what is left to settle and may go over it: the excess is credit. Its account is never a credit card, for the same reason as a transfer out of one.
- **Name**: unique by `normalizeText`, archived people included. The description of a settlement ("Acerto com Familiar A") keeps the name of that day.
- **Archive** only with a zero balance, so that no debt is hidden. If an edit of an old transaction brings a balance back, the person returns to the main list. **Delete** only someone without transactions, deleted ones included; it needs a connection.
- **Known limit**: an expense of the owner paid by the other person is not recorded, because no account of the owner moves. When the owner pays them back, that is an expense of its own, not a settlement.

## Recurring items (pending)

```mermaid
flowchart TD
  A([App or Hub opens]) --> B[Load active templates]
  B --> C{For each template:<br/>month m from lastGeneratedMonth+1<br/>to current month}
  C --> D{"today ≥ dayOfMonth of m<br/>(or m < current month)?"}
  D -- no --> C
  D -- yes --> E["set transactions/rec-{templateId}-{m}<br/>status: pending (merge, idempotent)"]
  E --> F[template.lastGeneratedMonth = m]
  F --> C
  C -- done --> G([Show pending list on Início])
  G --> H{Owner action}
  H -- Confirmar --> I["Batch: status confirmed + all effects<br/>(amount/date editable)"]
  H -- Saltar --> J["status: skipped (kept for history, no effects)"]
  H -- Desativar --> K[template.active = false]
```

## Edit and delete

| Operation | Implementation |
|---|---|
| Edit | The type never changes: another type is another transaction. One batch: `apply(old, −1)` followed by `apply(new, +1)` through the [Ledger Writer](../05-architecture.md#ledger-writer). This handles changes of account, month, statement, category, third party or Round Up |
| Delete | `deletedAt = now` + `apply(old, −1)` + `audit/` entry, with "Desfazer" for 10 s (re-apply). Undoing clears `deletedAt` and writes a second `audit/` entry, with action `restore` |
| Bridge-originated | Read-only in Finance (corrections come as reversal events from Tech) |
| Pending | Free edit or delete (no effects to reverse) |

An edit only recalculates what depends on the fields that changed:

- `statementPayments`: when the amount or the card that is paid changes ([allocation](credit-card-cycle.md#payment-allocation)).
- `accountingMonth` and `statementId`: when the date or the account changes. New closing or payment days of a card never move what is already recorded.
- `accountId` of an expense: when the payment method changes. A method that now points to another account does not move the expenses it already paid.
- `roundUp`: when the amount, the method or "Sem Round Up" changes.
- `thirdParty.shareCents`: when the person, the way of sharing or the amount changes. A part in euros ignores the amount.

A reversal always uses the values stored in the transaction, never a new calculation. The shared vector [`finance-effects.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/test-vectors/finance-effects.json) holds every row of the matrix.
