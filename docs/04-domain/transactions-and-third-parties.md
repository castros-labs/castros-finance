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
| `transfer` | − X | + X | neutral += X | If `toAccountId` is a card: payment allocation to statements ([card cycle](credit-card-cycle.md#payment-allocation)) |
| `investment` `out` (buy / contribution) | − X | + X (CA / PPR account) or — (trade) | neutral += X; `investedCents` += X | Trade, CA lot or PPR plan `investedCents` += X |
| `investment` `in` (sell) | + X | — | neutral += X; `investedCents` −= X | Trade (realised gain computed on holdings) |
| `settlement` `in` | + X | — | neutral += X | Third party −= X |
| `settlement` `out` | − X | — | neutral += X | Third party += X |

All rows also do `summaries/{M}.txCount += 1`. Every update uses `FieldValue.increment`, so the batch is commutative and safe offline (RNF-07).

**Example (RF-FIN-15):** an expense of 40,00 € at Hipermercado A, 50/50 with Familiar A, paid by Multibanco. Multibanco goes down by 40,00 €, `expenseCents` up by 20,00 €, `neutralCents` up by 20,00 €, and Familiar A's balance up by 20,00 € (he owes 20,00 €).

## Third parties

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

- `sharePct` ∈ {100 (default), 50, any 1–100}. `shareCents = round_half_even(X × sharePct / 100)`.
- The owner's own part (X − s) is what counts as personal expense or income.
- A third party's balance can be rebuilt from its transactions (integrity test, RF-FIN-17).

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
| Edit | One batch: `apply(old, −1)` followed by `apply(new, +1)` through the [Ledger Writer](../05-architecture.md#ledger-writer). This handles changes of account, month, statement, category, third party or Round Up |
| Delete | `deletedAt = now` + `apply(old, −1)` + `audit/` entry, with "Desfazer" for 10 s (re-apply) |
| Bridge-originated | Read-only in Finance (corrections come as reversal events from Tech) |
| Pending | Free edit or delete (no effects to reverse) |
