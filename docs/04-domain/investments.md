# Investments, Certificados de Aforro and PPR

> Requirements: RF-FIN-45…57 · Vectors: `finance-holdings.json` · Quotes job: [castros-hub seq-quotes](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-quotes.md).

## Portfolios

| `kind` | Example | Valuation | Movements |
|---|---|---|---|
| `etf` | Main ETF portfolio at Corretora C (e.g. `VWCE.DE`) | Holdings × daily quote | Trades (buy/sell) |
| `challenge` | Desafio portfolio at Corretora C (any ETFs) | Holdings × daily quote | Trades with `source: challenge` |
| `pie` | Pie da Corretora B | **Managed plan**: manual value updates | Contributions |
| `investedCashback` | Corretora A Cashback investido | Managed plan | Monthly Cashback investido entry |
| `roundUp` | Round Up das Corretoras A e B | Managed plan | Automatic contributions from expenses |

Instruments are free tickers (Yahoo format, e.g. `VWCE.DE`), so new ETFs can be added at any time. Crypto is out of the MVP.

## ETF holdings: average cost

```
value(trade)      = round_half_even(quantityMicros × unitPriceMicros / 10^10)         → cents
buy               : qty += q ; cost += value + fees
sell              : removed = round_half_even(cost × q / qty)
                    realised += value − fees − removed ; qty −= q ; cost −= removed
market value      = round_half_even(qty × quotePriceMicros / 10^10)
unrealised gain   = market value − cost
```

| Vector case | Quantity | Cost basis | Realised | Market value | Unrealised |
|---|---|---|---|---|---|
| Two VWCE buys (2,5 @ 134,56 €; 1,2 @ 138,12 € + 1 € fee), quote 141,25 € | 3,700000 | 503,14 € | 0,00 € | 522,62 € | **+19,48 €** |
| Fractional challenge buys + partial sale, quote 3,50 € | 0,500000 | 1,52 € | +0,06 € | 1,75 € | **+0,23 €** |

Holdings are **derived** in memory from the trades (a few hundred at most), not stored. Only the list of tickers with quantity > 0 is persisted.

```mermaid
sequenceDiagram
  autonumber
  actor O as Owner
  participant APP as castros-finance
  participant FS as Firestore
  participant GH as update-quotes job (bot)

  O->>APP: New trade: buy 1,2 VWCE.DE @ 138,12 € + 1,00 € fee (Corretora C)
  APP->>FS: batch: trades/{id} · transactions/{tx} investment out 166,74 € on Corretora C cash · Corretora C.balanceCents −16674 · summaries.investedCents +16674
  APP->>APP: recompute holdings → tickers with qty > 0
  APP->>FS: finance/market.activeTickers = ["VWCE.DE", …] (only if changed)
  GH->>FS: (weekday ~17:45 UTC) write quotes/VWCE.DE {priceMicros, asOf}
  FS-->>APP: snapshot → market value and unrealised gain refresh
```

## Managed plans

- **Contributions:** Round Up (automatic), manual contributions (an `investment out` from an account), Cashback investido.
- **Value:** "Atualizar valor" sets `currentValueCents` and `lastValueUpdateOn`. A reminder (optional, monthly) suggests updating it.
- **Gain** = current value − contributions. The plan shows "valor de há N dias".
- **Cashback investido entry:** one batch with an `income` "Cashback & Juros" on the Corretora A account **and** an `investment out` of the same amount into the Cashback investido plan. Net cash effect is 0. It counts as income and as invested.

## Certificados de Aforro (Série F)

```mermaid
stateDiagram-v2
  [*] --> grace: subscription (investment out → CA account)
  grace --> active: subscription + 3 months
  active --> active: quarterly capitalisation (net interest)
  active --> redeemed: redemption (investment in → account)
  redeemed --> [*]
  note right of grace
    No redemption allowed
    in the first 3 months
  end note
```

| Item | Rule |
|---|---|
| Capitalisation dates | Subscription date + 3, 6, 9… months, clamped to the month end (e.g. 31 Jan → 30 Apr → 31 Jul → 31 Oct → 31 Jan) |
| Reminder | Local notification on each date, per lot: "CA (lote de jan/2026): registar juros" |
| Entry | Net interest (after 28% IRS) **or** the current balance from AforroNet; interest = balance − previous balance |
| Accounting | Capital (`principalCents`) and accumulated net interest kept apart. Interest is a **valuation** (net worth), not monthly income |
| Bonuses | Permanence bonuses are already in the AforroNet balance, so nothing is computed separately |

## PPR

| Plan | Behaviour |
|---|---|
| Own PPR | Fixed monthly contribution as a recurring **pending** `investment out` (checking → PPR account). `investedCents` sums the confirmed contributions. **Day-28 reminder** to record interest or update the value. Gain = value − invested |
| PPR Familiar A / PPR Familiar B (`trackingOnly`) | Monthly checklist "entrega feita" (e.g. 100,00 €) with the yearly total. Optional value. **No movements in the owner's accounts and never in net worth** |
