# castros-finance

> Personal finance app of the **castros-labs** ecosystem. It replaces a complex spreadsheet with an offline-first Android app (Flutter) and the Finance module of [Castro's Hub](https://github.com/castros-labs/castros-hub).

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Status](https://img.shields.io/badge/status-specification-orange)
![Stack](https://img.shields.io/badge/stack-Flutter%20%2B%20Firebase-02569B)
![Cost](https://img.shields.io/badge/running%20cost-0%E2%82%AC-success)

## What it does

| Area | Highlights |
|---|---|
| **Quick entry** | An expense in ≤ 3 taps and < 10 s, fully offline, with the category chosen automatically |
| **Accounts** | Cash, checking, brokers, emergency fund, savings certificates, PPR and credit cards, with opening balances |
| **Credit cards** | Statement cycle 16 → 15. Spending is counted in the month the statement is **paid** (day 16). Advances, cashback, refunds, available limit |
| **Categorisation** | 4-level engine (entity + keyword, global keyword, entity + type, history) that learns from corrections |
| **Round Up** | Mirrors the brokers' card round-up, per payment method, skippable per transaction |
| **Investments** | ETF trades with average cost and daily quotes; managed plans (Pie, Cashback investido, Round Up); Certificados de Aforro lots; PPR |
| **Desafio & Calculadora** | 52-week savings challenge and an end-of-month allocation calculator |
| **Warranties & vehicles** | Invoice uploaded to Google Drive only when asked; IUC, insurance, inspection and maintenance alerts |
| **Bridge** | Money moved by the repair hobby (Castro's Tech) shows up as 1-tap pending items in a neutral category |

## Documentation

Start at **[docs/README.md](docs/README.md)**.

- Requirements: [US / RF](docs/01-requirements.md) · [Gherkin](docs/02-gherkin.md) · [Traceability](docs/03-traceability.md)
- Domain rules: [credit card cycle](docs/04-domain/credit-card-cycle.md) · [categorisation](docs/04-domain/categorization.md) · [Round Up](docs/04-domain/round-up.md) · [all](docs/04-domain/)
- [App architecture](docs/05-architecture.md) · [Screens](docs/06-screens.md) · [Seed data](docs/07-seed-data.md) · [Future ideas](docs/README.md#future-ideas)

Global architecture, Firestore schema, security rules and contracts live in [`castros-hub`](https://github.com/castros-labs/castros-hub/tree/main/docs). Business rules shared with the Hub (TypeScript) are pinned by **test vectors** in [`castros-hub/contracts/test-vectors`](https://github.com/castros-labs/castros-hub/tree/main/contracts/test-vectors).

## Tech stack

Flutter 3 · Dart 3 · Riverpod · go_router · Cloud Firestore (offline persistence) · Firebase Auth (Google) · Drift · WorkManager · flutter_local_notifications · local_auth · Crashlytics.

## Getting started (from R0)

```bash
cp dart-defines.example.json env/dev.json       # never commit env/*.json
firebase emulators:start --project demo-castros  # from castros-hub/firebase
flutter run --flavor dev --dart-define-from-file=env/dev.json
```

## Conventions

Trunk-based development, Conventional Commits, SemVer tags (`v1.2.0`), English code and docs, Portuguese (PT-PT) requirements and UI. No real financial data in code, fixtures or screenshots.

## License

[MIT](LICENSE) © castros-labs
