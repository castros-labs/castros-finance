# Round Up (mirror of the brokers' card round-up)

> Requirements: RF-FIN-35…37 · Gherkin: RU-01…08 · Vectors: `finance-round-up.json`.

## Rule

```
roundUpCents(amount, type, method, skipped) =
  0                                                      if type ≠ expense
                                                         or skipped
                                                         or method.roundUp.enabled = false
  0                                                      if amount mod step = 0
  (step − amount mod step) × multiplier                  otherwise
step = 100 (1 €), multiplier = 1 in the MVP (configurable later)
```

| Amount | Round Up | Account debited |
|---|---|---|
| 6,20 € | 0,80 € | 7,00 € |
| 10,00 € | 0,00 € | 10,00 € |
| 0,01 € | 0,99 € | 1,00 € |
| 43,74 € | 0,26 € | 44,00 € |
| 6,20 € with a 2 € step (future) | 1,80 € | 8,00 € |
| 6,20 € with ×3 (future) | 2,40 € | 8,60 € |

## Effects

```mermaid
flowchart LR
  E["Expense 6,20 €<br/>Cartão Corretora A"] --> A["Corretora A account<br/>−7,00 €"]
  E --> S1["summaries/M.expenseCents<br/>+6,20 €"]
  E --> S2["summaries/M.roundUpCents +0,80 €<br/>summaries/M.investedCents +0,80 €<br/>(neutral)"]
  E --> P["Portfolio 'Round Up Corretora A'<br/>contributedCents +0,80 €"]
```

- The Round Up is stored on the transaction (`roundUp: {cents, skipped, portfolioId}`). It is not a separate document, so editing or deleting the expense reverses it automatically.
- The destination is a **managed plan** portfolio (`kind: roundUp`). The broker buys the fractions. The app tracks contributions, and the owner updates the plan's value when convenient ([investments](investments.md#managed-plans)).

## Edge cases

| Case | Behaviour |
|---|---|
| Refund (income) of a rounded-up purchase | No negative Round Up: the brokers do not refund it either |
| ATM withdrawal from the broker card | It is a `transfer`, so no Round Up |
| Expense split with a third party | Round Up applies to the **full** amount charged to the card |
| Method changed while editing | Round Up recalculated for the new method (may become 0) |
| Broker card used abroad (another currency) | Out of scope: the app is EUR-only. The owner enters the EUR amount charged |
