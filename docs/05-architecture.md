# App architecture — castros-finance (Flutter)

> Container-level view: [castros-hub C4 L2](https://github.com/castros-labs/castros-hub/blob/main/docs/02-architecture/c4-containers.md). This document is the **component view of the Android app**. The Hub Finance module mirrors the same domain layer in TypeScript.

## Layers

```mermaid
flowchart TB
  subgraph presentation["presentation (Flutter widgets)"]
    UI["Screens · widgets · go_router"]
    CTRL["Riverpod controllers / notifiers"]
  end
  subgraph application["application (use cases)"]
    UC["AddTransaction · EditTransaction · DeleteTransaction<br/>ConfirmPending · ConfirmBridgeEvent · RecordTrade<br/>MarkDeadlineDone · CloseStatements · TakeNetWorthSnapshot"]
  end
  subgraph domain["domain (pure Dart — no Flutter, no Firebase)"]
    D1["Money · LisbonDate · AccountingMonth"]
    D2["CategorizationEngine · RoundUp · StatementRules"]
    D3["Holdings · Challenge · Allocation · NetWorth · WarrantyStatus"]
    D4["EffectsCalculator (effects matrix)"]
  end
  subgraph data["data / infrastructure"]
    LW["LedgerWriter (batch builder) · writeEffects"]
    REPO["Firestore repositories + mappers (generated contracts)"]
    DRV["DriveUploads (castros_core: Drift + WorkManager, page of what waits) · ReceiptTarget"]
    NOTIF["AlertScheduler (flutter_local_notifications)"]
    SEC["BiometricGate · SecureWindow (FLAG_SECURE)"]
  end
  UI --> CTRL --> UC
  UC --> domain
  UC --> LW & REPO & DRV & NOTIF
  LW --> D4
  REPO --> FS[("Firestore offline cache")]
  DRV --> GD[("Google Drive")]
```

**Dependency rule:** `presentation → application → domain`; `data` implements the interfaces declared in `application`. `domain` imports nothing from Flutter or Firebase, so it can be tested with plain `dart test` against the shared vectors.

## Source layout

```
lib/
├── main.dart                             # one entry; the flavor's config comes from --dart-define-from-file
├── app/                                  # router and Routes, bottom navigation, providers (composition root), shared texts
│   └── widgets/                          # widgets used by more than one feature
├── core/                                 # app glue; shared parts come from package castros_core (ADR-0011)
│   ├── auth/                             # Google sign-in + owner claim gate
│   ├── security/                         # BiometricGate (local_auth), SecureWindow (FLAG_SECURE)
│   ├── firebase/                         # init, emulators, offline persistence
│   ├── drive/                            # queue (Drift), WorkManager worker, folders, sha256 dedupe
│   ├── notifications/                    # LocalAlertScheduler of castros_core, with the channels of the app
│   └── telemetry/                        # Crashlytics wrapper (no PII)
├── contracts/                            # re-exports package:castros_contracts (ADR-0011) — never edit models
├── domain/                               # pure Dart
│   ├── setup/                            # rules of accounts, payment methods and categories
│   ├── shared/                           # app-only value types (Money, Micros, LisbonDate, YearMonth come from castros_contracts)
│   ├── ledger/                           # effects matrix, accounting month, Round Up, transaction rules, part of a third party, StatementRules (dues, status, allocation)
│   ├── receipts/                         # FiscalQrParser, ReceiptTextReader, NifValidator, rows of text (finance-receipt.json)
│   ├── categorization/
│   ├── bridge/                           # account and transaction of an event of castro's tech (finance-bridge.json)
│   ├── recurring/                        # dates of the recurring transactions (finance-recurring.json)
│   ├── home/                             # month comparison, balances, next days and cards of Início (finance-month-comparison.json); their order is in castros_core
│   ├── investments/                      # Holdings, managed plans, CA schedule
│   ├── challenge/ · allocation/ · networth/ · warranties/ · vehicles/
├── application/                          # use cases + repository interfaces, by area (setup/, ledger/, …)
├── data/                                 # Firestore repositories; firestore_ledger_repository.dart is the LedgerWriter
│                                         # write_effects.dart: the same increments for a batch and for a server transaction
└── features/                             # one folder per screen group (see 06-screens.md)
    ├── home/ · quick_add/ · transactions/ · accounts/ · cards/ · rules/
    ├── investments/ · savings/ · challenge/ · allocation/
    ├── warranties/ · vehicles/ · third_parties/ · recurring/ · pending/ · bridge/
    └── settings/ · onboarding/ · payment_methods/ · categories/ · more/
test/
├── domain/vectors_test.dart              # loads castros-hub/contracts/test-vectors/finance-*.json
├── domain/…                              # unit tests (coverage ≥ 80%)
├── features/…                            # widget tests (quick add ≤ 3 taps, forms)
└── goldens/                              # main screens, light + dark
```

`import_lint` rules (in `analysis_options.yaml`, checked by `dart run tool/check_boundaries.dart`): `domain/**` may not import `package:flutter`, `material_ui`, `cloud_firestore` or `features/**`. `application/**` may not import `cloud_firestore` or `features/**`, and `features/**` may not import `cloud_firestore`. `features/x` may not import `features/y`: the same script checks every pair, shared widgets live in `app/widgets`, and screens open each other by path (`app/routes.dart`). Nothing imports castros-tech.

## Ledger writer

Every money-affecting write goes through **one** component that turns a domain operation into a Firestore `WriteBatch`. Nothing else writes transactions, balances, summaries or statements.

```mermaid
sequenceDiagram
  autonumber
  participant UC as AddTransaction (use case)
  participant EC as EffectsCalculator (domain)
  participant AM as AccountingMonth (domain)
  participant SA as StatementRules (domain)
  participant LW as LedgerWriter
  participant FS as Firestore (local cache)

  UC->>AM: accountingMonth(date, card?)
  AM-->>UC: "2026-02", statementId "cartaoB_2026-02"
  UC->>EC: effects(tx, categoryKind, roundUp, share)
  EC-->>UC: deltas {accounts, summary, statement, entityStats, thirdParty, portfolio}
  opt Transfer to a credit card
    UC->>SA: allocate(amount, cachedStatements)
    SA-->>UC: statementPayments {statementId: cents}
  end
  UC->>LW: commit(tx, deltas)
  LW->>LW: batch.set(tx) + batch.update(... FieldValue.increment(delta) ...) + batch.set(receipt)
  LW->>FS: batch.commit() (returns immediately offline)
  FS-->>UC: local snapshot updated → UI refreshes
  Note over FS: Synced to the server when online. Increments merge safely across devices.
```

| Operation | Batch content |
|---|---|
| add | `set(tx)` + `apply(+1)` |
| edit | `update(tx)` + `apply(old, −1)` + `apply(new, +1)` |
| add or edit, with a new entity | the same + `set(entity)` with its first `categoryStats` |
| delete | `update(tx.deletedAt)` + `apply(old, −1)` + `set(audit entry)` |
| undo delete | `update(tx.deletedAt = null)` + `apply(+1)` + `set(audit entry, restore)` |
| confirm pending | `update(tx.status)` + `apply(+1)` |
| confirm a bridge event | **Server transaction**, not a batch: `set(tx, bridge-{eventId})` + `apply(+1)` + `update(event)` + optional `fundingKeyMap` |
| change the account of a bridge transaction | as edit |

Effects are added per document before writing, so an edit that changes nothing in a document does not touch it. Summaries and statements are created by their first transaction, with `set(merge)`. `deletedAt` uses the device's clock: a server timestamp reads as null until it is confirmed, so a transaction deleted offline would stay on the list.

**Write receipt:** increments are not idempotent, and the SDK sends a batch again when its confirmation is lost, with nothing that tells the server it is the same one. `FinanceStore.commit` therefore adds a new document of [`finance/main/writes`](https://github.com/castros-labs/castros-hub/blob/main/docs/03-data/firestore-schema.md#financemainwriteswriteid) to every batch, the setup ones included, and the rules only let it be created. A repeated batch is refused as a whole, offline queues included. When the server answers `permission-denied`, the app reads the receipt from the server: if it exists, the batch had been applied and the owner sees nothing; otherwise the usual warning appears.

**Bridge events:** `FirestoreBridgeRepository` reads the event, the account and, for a reversal, where the original is, inside `DomainStore.onServer`, and writes only if the event is still what the owner saw. It needs a connection and no receipt: an event that is already confirmed returns the transaction it has.

**Versions:** an edit reverses the transaction as this device knows it. If another device changed it meanwhile, those increments would be wrong. Every update that moves balances therefore writes a new [`version`](https://github.com/castros-labs/castros-hub/blob/main/docs/03-data/firestore-schema.md#financemaintransactionstxid) that names the one it was made from, and the rules refuse the whole batch when that is no longer the version on the server. The repository returns the transaction as it was written, so "Desfazer" and a second offline edit continue from the right version.

A refused change is gone, so the owner has to know. When the server answers `permission-denied`, `FinanceStore` compares the versions and `lostChanges` opens a dialog with the name of the transaction. The SDK does not tell a restarted app about the writes it had waiting, so `UnansweredChanges` keeps the receipts of these updates in the preferences of the phone (ids only) until they are answered. The next start waits until everything is sent and looks for the receipts on the server: a missing one was refused.

The TypeScript twin in the Hub (`src/features/finance/data/ledgerWrites.ts`) uses the same effects, but writes in a server transaction: it needs a connection, calculates from what is stored at that moment, and needs no receipt, because the version tells whether its own write already got in. The shared vectors and an integration test in the emulator (same operations from both clients → identical summaries) keep them aligned.

### Changes only: reference collections

`CachedCollection` (in `castros_core`, shared with the Tech app) keeps accounts, payment methods, categories, portfolios, entities, category rules, statements, third parties and recurring in sync without reading them in full on every open (RF-HUB-42). The screen listens to the copy on the phone (`ListenSource.cache`); a second listener asks the server for `updatedAt > mark`, and what it receives lands in the same copy.

The **mark** is the newest `updatedAt` the server confirmed. It is kept in the preferences of the phone with the number of documents, without names or amounts, and it is removed when the session ends. `SyncPolicy` reads the whole collection again when:

- there is no mark: first open, after signing out, or the collection is empty;
- the copy has fewer documents than the mark says;
- `finance/main.lastDeletionAt` changed: a deleted document never shows up in a query of changes, so `FinanceStore.deleteForGood` writes it with every physical delete. If the app is already following the whole collection when it changes, that listener stays open and the full read happens at the next opening;
- 30 days passed since the last full read, or the clock of the phone went back.

With an empty copy the screen waits for the server, so that an existing account never looks like a new one. A new repository that writes to one of these collections must set `updatedAt`.

## State management and data flow

- **Riverpod** providers expose Firestore streams (`snapshots(includeMetadataChanges: true)`), so the UI can show "pendente de sincronização" via `hasPendingWrites`.
- Lists use the **current month only** by default (`accountingMonth == M`), plus paging on scroll. This keeps reads low (RNF-02).
- Rules, entities, categories, accounts and payment methods are small collections loaded once and kept in memory.

## Local storage (Drift)

| Table | Purpose |
|---|---|
| `uploads` (`castros_core`, a database of its own) | Drive uploads (state machine in [castros-hub seq-drive-upload](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-drive-upload.md)) |
| `app_prefs` | Last opened month, last background timestamp (biometric re-lock) |

Firestore's own offline persistence holds all domain data. Drift holds only device-local state. The step of the setup wizard is a single number and lives in `shared_preferences` (`finance.onboardingStep`).

## Security components

| Component | Behaviour |
|---|---|
| `BiometricGate` | Shown at cold start and when resuming after > 2 min in background. `local_auth` with device-credential fallback. Blocks the router until it succeeds |
| `SecureWindow` | `FLAG_SECURE` set in `MainActivity.onCreate` (always on in finance) |
| `Telemetry` | Crashlytics: no custom keys with amounts, entity names or descriptions. Lint rule forbids interpolating `Transaction` fields into logs |
| Sign-out | `FirebaseAuth.signOut` + `clearPersistence()` + wipe Drift tables |

## Key packages

| Concern | Package |
|---|---|
| State / routing | `flutter_riverpod`, `go_router` |
| Firebase | `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_crashlytics` |
| Google / Drive | `google_sign_in` (authorisation API for `drive.file`), `http` |
| Local DB / background | `drift`, `workmanager` |
| Notifications | `flutter_local_notifications`, `timezone`, both through `castros_core` |
| Security | `local_auth` |
| Media | `pdfOfPhotos` (pages → one PDF) and `crypto` (sha256), both in `castros_core` |
| Receipt reading (on-device, ADR-0012) | `google_mlkit_document_scanner`, `google_mlkit_barcode_scanning`, `google_mlkit_text_recognition`, `file_selector`; Android's `PdfRenderer` through a method channel |
| Charts | `fl_chart` |
| Models | Package `castros_contracts` from castros-hub ([ADR-0011](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0011-shared-dart-packages.md)): plain Dart classes generated from the JSON Schemas by the in-repo generator ([ADR-0013](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0013-contract-code-generation.md)); no `build_runner` |

## Testing pyramid

| Level | What | Gate |
|---|---|---|
| Unit (domain) | All rules + **shared vectors** (`finance-*.json`) | ≥ 80% coverage, required |
| Widget | Quick add (≤ 3 taps), forms validation, pending confirm | Required |
| Golden | Início, Movimentos, Património (light/dark) | Required on main screens |
| Integration | Emulator: add/edit/delete keeps balances and summaries consistent; Hub vs app parity | Nightly / pre-release |
