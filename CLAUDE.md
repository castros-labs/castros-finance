# CLAUDE.md — castros-finance

Talk to the owner in **European Portuguese (PT-PT)**. Code, comments, commit messages and READMEs are in English. UI strings are in PT-PT.

## What this repo is

- **castros-finance**: Flutter (Android) personal finance app. Riverpod, go_router, Drift, FlutterFire.
- Shared code comes from two packages in `castros-hub/packages` ([ADR-0011](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0011-shared-dart-packages.md)):
  - `castros_contracts`: generated models, `Money`, dates.
  - `castros_core`: Firebase init, sign-in + owner gate, biometric lock, `FLAG_SECURE`, Drive queue, theme.
  - Locally, a git-ignored `pubspec_overrides.yaml` points to `../castros-hub/packages/…`. Fix shared code in the package, never by copying it here.
- **The documentation is the specification.** If code and docs disagree, ask the owner; when the decision changes, the docs change in the same PR.

## Where to look (read only what the current slice needs)

| Topic | File |
|---|---|
| User stories and RF-FIN-xx | `docs/01-requirements.md` |
| Gherkin scenarios | `docs/02-gherkin.md` |
| Business rules | `docs/04-domain/` |
| Layers, source layout, lint boundaries | `docs/05-architecture.md` |
| Screens | `docs/06-screens.md` |
| Seed data for development | `docs/07-seed-data.md` |
| Release order and approach, schema, rules, ADRs | `../castros-hub/docs/` |

## How we work

1. Releases in order **R0 → R6**, one slice (a few RFs) per session.
2. Start every slice in **plan mode**: read the RFs, Gherkin and domain docs of the slice, propose the plan, and wait for the owner's OK before writing code.
3. Implement until it **builds and opens on the emulator**. `flutter analyze` must be clean.
4. **No automated tests during the slices.** Everything is tested in the **Grande teste final** after R6. Do not add test files unless the owner asks.
5. One PR per slice, small commits, Conventional Commits. List the RF ids in the PR description.
6. **Never `git push`, deploy or publish without asking.**

## Rules that are never broken

- **Money is integer cents**, rounding **half-even**. Never `double` for money.
- `domain/**` is pure Dart: no `package:flutter`, no `cloud_firestore`, no `features/**` (see the `import_lint` rules in `docs/05-architecture.md`).
- **Never import anything from castros-tech.** Repair money arrives only through `bridge/` events built from the contracts.
- **Generated models are never edited by hand.** Change the schema in castros-hub and regenerate.
- **Secrets and config** only in the git-ignored `env/*.json` (from `dart-defines.example.json`), `key.properties` and keystores. Never read, print or commit them.
- **No real financial data** until the final test passes. Use `docs/07-seed-data.md`. No amounts, entity names or descriptions in logs or Crashlytics.
- **0 €/month**: Firebase Spark only.

## Commands

| What | Command |
|---|---|
| First setup | `cp dart-defines.example.json env/dev.json` · create the git-ignored `pubspec_overrides.yaml` (see README) · Flutter is at `C:\Users\Thinkpad\dev\flutter\bin` |
| Dependencies | `flutter pub get` |
| Run (dev) | `flutter run --flavor dev --dart-define-from-file=env/dev.json` |
| Analyze | `flutter analyze --fatal-infos` · `dart format --set-exit-if-changed .` · boundaries: `dart run tool/check_boundaries.dart` |
| Emulators | in `../castros-hub`: `npm run emulators`; owner claim: `node scripts/admin/set-owner-claim.ts --emulator --email <e>` |
| Build APK (prod) | `flutter build apk --flavor prod --dart-define-from-file=env/prod.json` |
