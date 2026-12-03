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

## App: Início (home)

| Block | Data | Reads |
|---|---|---|
| Registo rápido | — | — |
| Saldos | Accounts (carousel), card available limit | accounts (~12 docs, cached) |
| Este mês | Income, expenses, savings rate, activities | 1 × `summaries/{M}` |
| Pendentes | Pending transactions (recurring + bridge), closed statements with due > 0 | 1 query each |
| Próximos alertas | Next 30 days (vehicles, warranties, CA, PPR, card) | Local schedule mirror (Drift) |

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

Every widget shows the period and an "atualizado às" timestamp. A yearly view reads ≤ 30 documents (RNF-02).
