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
| **Receipt scan** | Scan the receipt while adding an expense: amount, date and entity are read on the phone from the AT QR (or the text), and the PDF goes to Google Drive |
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

## Getting started

Flutter 3.50+ (Android SDK, an emulator or a phone) and Node + Java 25+ for the Firebase emulators in [castros-hub](https://github.com/castros-labs/castros-hub). Clone castros-hub next to this repository.

```bash
cp dart-defines.example.json env/dev.json        # never commit env/*.json
```

Create `pubspec_overrides.yaml` (git-ignored) to use the shared packages from the castros-hub checkout:

```yaml
dependency_overrides:
  castros_contracts:
    path: ../castros-hub/packages/castros_contracts
  castros_core:
    path: ../castros-hub/packages/castros_core
```

With the overrides, `flutter pub get` rewrites `pubspec.lock` to local path sources. Never commit that change: `git checkout pubspec.lock` before committing.

```bash
# in ../castros-hub
npm install && npm run emulators                 # Auth + Firestore emulators (project demo-castros)

# here
flutter pub get
flutter run --flavor dev --dart-define-from-file=env/dev.json
```

On the sign-in screen, "Conta de teste (emulador)" signs in with any e-mail. Give it the owner claim in castros-hub with `node scripts/admin/set-owner-claim.ts --emulator --email <that e-mail>`, then sign in again.

The `dev` flavor (`pt.castroslabs.finance.dev`, "Finance DEV") and `prod` (`pt.castroslabs.finance`) install side by side. Real Google sign-in needs the Firebase project and its OAuth client (R0 checklist in castros-hub `docs/06-operations/environments.md`).

For a real project, set `USE_EMULATORS` to `"false"` and fill `FIREBASE_API_KEY`, `FIREBASE_APP_ID` and `FIREBASE_MESSAGING_SENDER_ID` in `env/<flavor>.json` from the Firebase console (Project settings > Your apps > the flavor's Android app). No `google-services.json` is needed ([castros_core README](https://github.com/castros-labs/castros-hub/blob/main/packages/castros_core/README.md#configuration)).

Checks: `flutter analyze --fatal-infos`, `dart format --set-exit-if-changed .`, `dart run tool/check_boundaries.dart`.

## Conventions

Trunk-based development, Conventional Commits, SemVer tags (`v1.2.0`), English code and docs, Portuguese (PT-PT) requirements and UI. No real financial data in code, fixtures or screenshots.

## License

[MIT](LICENSE) © castros-labs
