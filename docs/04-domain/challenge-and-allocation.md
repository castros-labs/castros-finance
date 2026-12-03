# Desafio 52 semanas and Calculadora de Alocação

> Requirements: RF-FIN-58…62 · Vectors: `finance-challenge.json`, `finance-allocation.json`.

## Desafio 52 semanas

```
factorMicros = round_half_even(annualGoalCents × 10^4 / 1378)        (1378 = 1 + 2 + … + 52)
week(n)      = round_half_even(n × factorMicros / 10^4)   cents, n = 1…51
week(52)     = annualGoalCents − Σ week(1…51)                          (absorbs rounding → exact goal)
month(n)     = month of the n-th Sunday of the year (week 52 → December if the year has fewer Sundays)
target(month)= Σ week(n) for the weeks of that month
```

The Sunday rule reproduces the week grouping of the current spreadsheet (Jan 1–4, Feb 5–8, Mar 9–13, Apr 14–17, May 18–22, Jun 23–26 in 2026).

**Rounding residue:** week 52 is always the 52nd Sunday, which always falls in December, so any cent of rounding (for goals that do not divide evenly) lands in **December**. The year always sums exactly to the configured goal. Vector case: goal 1 234,57 € in 2028 → factor 0,895914 €, December target 180,97 €, total exactly 1 234,57 €.

### 2026, goal 1 000,00 € (from the vectors; factor = 0,725689 €)

| Month | Weeks | Target | Accumulated |
|---|---|---|---|
| Janeiro | 1–4 | 7,26 € | 7,26 € |
| Fevereiro | 5–8 | 18,87 € | 26,13 € |
| Março | 9–13 | 39,91 € | 66,04 € |
| Abril | 14–17 | 45,00 € | 111,04 € |
| Maio | 18–22 | 72,57 € | 183,61 € |
| Junho | 23–26 | 71,12 € | 254,73 € |
| Julho | 27–30 | 82,72 € | 337,45 € |
| Agosto | 31–35 | 119,74 € | 457,19 € |
| Setembro | 36–39 | 108,85 € | 566,04 € |
| Outubro | 40–43 | 120,46 € | 686,50 € |
| Novembro | 44–48 | 166,91 € | 853,41 € |
| Dezembro | 49–52 | 146,59 € | **1 000,00 €** |

### Monthly status

| Field | Source |
|---|---|
| Target, accumulated | Formula above |
| Done | Checkbox; optionally linked to trades `source: challenge` of that month |
| Current value | Holdings of the challenge portfolio × quotes (automatic) |
| Profit / loss | Current value − accumulated invested (€ and %) |

## Calculadora de Alocação (end of month)

```mermaid
flowchart TD
  A([Open Calculadora]) --> B["For each account with a buffer:<br/>surplus = balance − buffer<br/>(may be negative)"]
  B --> C["gross = Σ surplus"]
  C --> D["Commitments of the month:<br/>• Desafio target (if not done)<br/>• Fundo de Emergência<br/>• Certificados de Aforro<br/>• PPR<br/>• others (configurable)"]
  D --> E["available = gross − Σ commitments"]
  E --> F{available ≥ 0 ?}
  F -- yes --> G["Show 'Disponível para ETFs: X €'"]
  F -- no --> H["Show 'Défice: X €' in red<br/>+ which accounts are below the buffer"]
```

### Vector cases

| Case | Accounts (balance − buffer) | Commitments | Result |
|---|---|---|---|
| Positive surplus | Banco A 967,75 − 500; Corretora B 620 − 500; Corretora A 550 − 500 → 637,75 € | Desafio 18,14 € + FE 100 € + PPR 0 € | **519,61 €** for ETFs |
| An account below its buffer | Banco A 420 − 500 = −80; Corretora B 700 − 500 = 200 → 120 € | FE 50 € | **70,00 €** |
| Deficit | Banco A 550 − 500 = 50 € | CA 100 € | **Défice 50,00 €** |

Not flooring at zero matches the spreadsheet. An account below its buffer must be topped up before investing.
