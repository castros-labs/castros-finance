# Documentation — castros-finance

| # | Document | Language | Content |
|---|---|---|---|
| 01 | [Requirements](01-requirements.md) | PT | 30 user stories (`US-FIN`), 76 functional requirements (`RF-FIN`) with acceptance criteria |
| 02 | [Gherkin](02-gherkin.md) | PT | Executable acceptance scenarios: credit card cycle, categorisation, Round Up |
| 03 | [Traceability](03-traceability.md) | PT | `US → RF → test case` matrix |
| 04 | [Domain rules](04-domain/) | EN | [Transactions & third parties](04-domain/transactions-and-third-parties.md) · [Credit card cycle](04-domain/credit-card-cycle.md) · [Categorisation](04-domain/categorization.md) · [Round Up](04-domain/round-up.md) · [Investments, CA & PPR](04-domain/investments.md) · [Desafio & Calculadora](04-domain/challenge-and-allocation.md) · [Warranties, vehicles & alerts](04-domain/warranties-vehicles-alerts.md) · [Net worth & dashboards](04-domain/net-worth-and-dashboards.md) |
| 05 | [App architecture](05-architecture.md) | EN | Flutter layers, components, offline ledger writer, notifications, local storage |
| 06 | [Screens](06-screens.md) | EN | App navigation and the Hub Finance module |
| 07 | [Seed data](07-seed-data.md) | EN | The 23 categories, optional starter rules, default settings |

## Global documents (in castros-hub)

- Non-functional requirements `RNF-01…32`: [castros-hub/docs/01-requirements/non-functional-requirements.md](https://github.com/castros-labs/castros-hub/blob/main/docs/01-requirements/non-functional-requirements.md)
- Firestore schema (`finance/**`): [castros-hub/docs/03-data/firestore-schema.md](https://github.com/castros-labs/castros-hub/blob/main/docs/03-data/firestore-schema.md)
- Bridge (producer and consumer): [castros-hub/docs/04-flows/seq-bridge.md](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-bridge.md)
- Quotes job: [castros-hub/docs/04-flows/seq-quotes.md](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-quotes.md)
- Drive uploads: [castros-hub/docs/04-flows/seq-drive-upload.md](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-drive-upload.md)

## Shared test vectors

| Rule | File in `castros-hub/contracts/test-vectors/` |
|---|---|
| Credit-card accounting month and statement period | `finance-accounting-month.json` |
| Categorisation engine | `finance-categorization.json` |
| Round Up | `finance-round-up.json` |
| Desafio 52 semanas | `finance-challenge.json` |
| Calculadora de Alocação | `finance-allocation.json` |
| Holdings (average cost) | `finance-holdings.json` |

The Dart (this app) and TypeScript (Hub) implementations must pass the same vectors. The vectors were generated from a reference implementation written during the specification, so all the figures in these docs come from code, not from hand calculation.

## Future ideas

Not scheduled (no deadlines). To explore later, within the 0 € constraint:

| Idea | Notes |
|---|---|
| **AI agent: invoice → transaction** | Take a photo or screenshot of an invoice or receipt and pre-fill the fields (amount, date, entity, category suggestion, "Tem garantia"). First step: on-device text recognition (offline, free) + parsing rules; an LLM only if a free option fits the privacy rules. The owner always confirms before saving. See the [global roadmap](https://github.com/castros-labs/castros-hub/blob/main/docs/07-roadmap.md#future-ideas--ai-agents-exploration) |
| Per-category budgets | Deferred in Phase 3 |
