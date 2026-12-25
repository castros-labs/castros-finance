# Net worth and dashboards

> Requirements: RF-FIN-38…44.

## Net worth

| Bucket | Included | Value |
|---|---|---|
| Liquidez | Accounts `cash`, `checking`, `broker` (cash part) with `includeInNetWorth` | `balanceCents` |
| Fundo de Emergência | Accounts `emergencyFund` | `balanceCents` |
| ETFs | Portfolios `etf`, `challenge` | Σ holdings × latest quote (cost if no quote) |
| Planos geridos | Portfolios `pie`, `investedCashback`, `roundUp` | `currentValueCents` (or contributions if never updated) |
| Certificados de Aforro | Active lots | `currentBalanceCents` |
| PPR | Own plans (not `trackingOnly`) | `currentValueCents` |
| Cartões | Accounts `creditCard` | `balanceCents` (negative = debt) |
| Terceiros (optional toggle) | Third parties | Σ `balanceCents` (receivables − payables) |

**Total** = sum of the buckets. **Progress** = total / `netWorthGoals[year]`.

### Monthly snapshots

```mermaid
sequenceDiagram
  autonumber
  participant APP as App or Hub (first open in a new month)
  participant FS as Firestore
  APP->>FS: get netWorthSnapshots/{previous month}
  alt Missing
    APP->>APP: compute buckets with current balances and latest quotes
    APP->>FS: create netWorthSnapshots/{previous month} (create-only, idempotent)
  end
```

The snapshot is taken at the first open after the month changes. It is therefore an approximation of the month-end value: transactions entered later for the previous month are not re-applied. The dashboard flags snapshots taken more than 5 days into the month.

## Monthly KPIs

| KPI | Definition (from `summaries/{M}`) |
|---|---|
| Rendimentos | `incomeCents` |
| Gastos | `expenseCents` |
| Atividades (Segunda Mão), lucro líquido | `activityInCents − activityOutCents` |
| Poupança | `incomeCents + activityNet − expenseCents` |
| Taxa de poupança | Poupança / `incomeCents` = (`incomeCents` + activityNet − `expenseCents`) / `incomeCents`. If `incomeCents` = 0 the rate is shown as "—" (never divides by zero) and the absolute Poupança is still shown |
| Round Up do mês | `roundUpCents` |
| Investido no mês | `investedCents` |

Neutral movements (transfers, card payments, investments, settlements, third-party shares, bridge) **never** enter these KPIs.

### Comparison with last month

`MonthComparison` (`lib/domain/home/`) compares the current month so far with the previous month **up to the same day**, from the `*ByDay` maps of the two summaries. Shared vector: [`finance-month-comparison.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/test-vectors/finance-month-comparison.json).

| Case | Rule |
|---|---|
| Last day of the month, or a day that the previous month does not have | Compares with the whole previous month, from its totals |
| Card purchase made before the month it counts in | Counts on day 1 of that month, in both months |
| The days of the previous month do not add up to its totals (recorded before the days existed) | The figures appear without a comparison |
| Savings rate | Whole percent, rounded half-even; the difference is in points |
| Top 3 categories | Expense categories above zero; "Por categorizar" takes part like a category. Ties go by category id, with "Por categorizar" last |

## App: Início (home)

| Card | Content | Tapping opens |
|---|---|---|
| **Atenção** (always first) | Recurring to review, statements to pay, at most 3 pending items and "Ver todos (N)", then card payments and recurring items of the next 7 days. "Nada pendente" when empty | The item, the card or the recurring transaction |
| Saldos | **Disponível** (cash and current accounts, not archived) and a carousel of accounts; a card shows its debt and available limit | Transactions of that account |
| Este mês | Income, expenses, activities (if any) and savings rate, each against the same day last month; top 3 categories | Transactions of the month with the same filter |
| Round Up | This month and total. Hidden while no method uses it and nothing was saved | Transactions with Round Up |

- **Eye button:** replaces every amount on Início with "•••" (screen readers say "Valor escondido"). The choice stays on the device; other screens and notifications do not change.
- **Personalizar Início:** order and hidden cards in `system/settings.dashboards.finance`. Writes only that field, because the Hub and the Tech app share the document.
- **Freshness:** "Atualizado agora", or "Atualizado às hh:mm" while the data comes from the cache.
- The challenge, warranties, vehicles and the bridge join these cards in their own releases.

### Reads

Início never reads the transactions of the month. It listens to `finance/main`, `system/settings`, 2 summaries, the pending transactions and 9 reference collections: accounts, payment methods, categories, entities, category rules, statements, third parties, recurring and portfolios. The reference data is needed to create, review and confirm recurring items.

The reference collections come from the copy on the phone, and the server is only asked for their changes ([Changes only](../05-architecture.md#changes-only-reference-collections)). A normal open reads:

| What | Documents |
|---|---|
| `finance/main`, `system/settings`, 2 summaries | 4 |
| 9 reference collections | 9 (a query without results is charged as one) + the documents that changed |
| Pending transactions | as many as there are |

Measured in the emulator: **9 reads for the reference collections with 3 entities and with 203**, instead of one per document. A full read (first open, after signing out, after a delete, every 30 days) is above the 30 of RF-HUB-42, which excludes it.

## Hub: Finance dashboard

| Widget | Source | Release |
|---|---|---|
| Saldos por conta e plafonds | accounts | R1 |
| Rendimentos vs. Gastos (12 months, bars) | 12 × summaries | R1 |
| Taxa de poupança (line) | summaries | R1 |
| Gastos por grupo / categoria (month and year) | summaries `byGroup`, `byCategory` | R1 |
| Atividades: Segunda Mão | summaries `activity*` | R1 |
| Round Up | summaries `roundUpCents` | R1 |
| Extratos dos cartões | cardStatements (current + last 3) | R1 |
| Património vs. objetivo anual (€ and %) | netWorthSnapshots + live total | R4 |
| Carteira: investido vs. valor, mais-valia | trades (derived) + quotes | R4 |
| Desafio (12-month progress) | challenges/{year} + holdings | R4 |
| Calculadora de Alocação | accounts + allocation/settings | R4 |
| Acertos pendentes (terceiros) | thirdParties | R1 |
| Garantias a expirar · Veículos (countdown 90 d) | warranties, vehicleDeadlines | R4 |

Every widget shows its period, and the page one "atualizado às" label. A yearly view reads ≤ 30 documents (RNF-02).

- **Month picker:** the current month is compared with the same day of the previous one; a past month, with the whole previous month.
- **Month or year:** the year goes from January to the chosen month, so it fits in the 12 summaries already read.
- **Groups** are headings with their categories below. Only the categories, months, accounts, statements and third parties open a list.
- **Savings rate:** the axis stops at -100 %, so that a month with almost no income does not flatten the others. The table has the real value.
- **Reads per normal open:** 12 summaries and 5 for the reference data and `main`, about 17. The page never reads transactions.
