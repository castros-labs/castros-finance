# Auto-categorisation algorithm

> Requirements: RF-FIN-21…27 · Gherkin: CAT-01…18 · Vectors: `finance-categorization.json` (21 cases). The engine is a **pure function** implemented in Dart (`lib/domain/categorization/`) and TypeScript (`src/domain/finance/categorization/`). Both run the same vectors.

## Signature

```
categorize(tx, rules, entityStats, categoryKinds) -> { categoryId | null, source, ruleId | null }
source ∈ { ruleCompound, ruleEntity, history, manual, uncategorized }
```

## Precedence

| Level | Rule kind | Matches when | Result `source` | Applied |
|---|---|---|---|---|
| 0 | Neutral types | `type` ∈ {transfer, investment, settlement} | `manual` (system category) | Automatic |
| 1a | `entityKeyword` | same entity **and** keyword found in description **and** (no type filter or same type) | `ruleCompound` | Automatic |
| 1b | `globalKeyword` | keyword found in description (any entity) **and** type filter ok | `ruleCompound` | Automatic |
| 2 | `entityType` | same entity **and** same transaction type | `ruleEntity` | Automatic |
| 3 | History | entity's top category of the same kind has **≥ 2 uses** and **≥ 50%** of that entity's uses of that kind | `history` | **Suggestion** (highlighted, kept unless changed) |
| 4 | — | nothing matched | `uncategorized` | "Por categorizar" |

**Ties** inside a level: lower `priority` first, then the **longer keyword**, then `id` (deterministic). In the history: more uses, then category `id`.

**A category has to suit the type.** `categoryKinds` holds the active categories. A rule only counts if its category is there and suits the transaction type (see *Kinds* below); otherwise the next rule is tried. So `gasolina` → Veículos never touches an income, and a rule stops working while its category is archived. The history leaves the same categories out of its uses.

**Without a description**, the engine first runs with an empty text, so the rules and the history of the entity decide. If the result is `uncategorized`, it runs again with the **name of the entity** as the text: a first purchase at "Farmácia A" already gets Saúde from the starter rule `farmacia`, but never against "Sempre para Farmácia A".

**Text normalisation** (description, keywords, entity names): Unicode NFD → strip diacritics → lower-case → collapse whitespace → trim. Matching is therefore **case-insensitive and accent-insensitive**. A keyword is a **prefix** that must **start at a word boundary**: `(^|[^a-z0-9]) + keyword`. Punctuation and hyphens count as boundaries.

| Keyword | Text | Match |
|---|---|---|
| `gasol` | Gasóleo | ✔ (prefix) |
| `gasoleo` | GASÓLEO aditivado | ✔ |
| `gasóleo` | gasoleo | ✔ |
| `gasol` | Megasolina | ✘ (middle of a word) |
| `propina` | Propina (Janeiro) | ✔ |
| `anual` | Assinatura-anual | ✔ (hyphen is a boundary) |
| `wo` | Workshop | ✔. Keywords shorter than 3 letters trigger a warning in the UI |

These cases are the `keywordMatch` section of `finance-categorization.json`.

**Kinds:** for rules and history, `expense` transactions consider categories of kind `expense` or `activity`; `income` considers `income` or `activity`.

## Sequence — quick add with categorisation

```mermaid
sequenceDiagram
  autonumber
  actor O as Owner
  participant UI as Quick add sheet
  participant C as CategorizationEngine (pure)
  participant R as RulesCache (Riverpod, from Firestore cache)
  participant LW as LedgerWriter
  participant FS as Firestore (local cache → server)

  O->>UI: 43,74 → entity "Hipermercado A" (recent)
  UI->>R: rules (enabled), entityStats["hiperA"]
  R-->>UI: cached lists (no network)
  UI->>C: categorize({type: expense, entity: hiperA, description: ""})
  C-->>UI: {supermarket, ruleEntity}
  UI-->>O: Chip "Supermercado" (tap to change)
  O->>UI: Edit description "Gasolina 95"
  UI->>C: categorize(… description "Gasolina 95")
  C-->>UI: {vehicles, ruleCompound}
  UI-->>O: Chip "Veículos · regra"
  O->>UI: Guardar
  UI->>LW: save(tx with categoryId, categorySource)
  LW->>FS: batch(tx, balances, summary, statement, entityStats.vehicles += 1)
  LW->>FS: rule.hits += 1 (separate write)
  FS-->>UI: local write committed (pending sync)
```

## Activity — engine

```mermaid
flowchart TD
  A([tx]) --> B{type is transfer,<br/>investment or settlement?}
  B -- yes --> B1[System category:<br/>card transfer → Pagamento de Cartão<br/>transfer → Transferência<br/>investment → Investimento<br/>settlement → Acerto Terceiros] --> Z([result])
  B -- no --> C[normalise description]
  C --> D{"L1a: entityKeyword rules<br/>for this entity whose keyword<br/>matches at a word start?"}
  D -- yes --> D1[best by priority, keyword length, id<br/>source = ruleCompound] --> Z
  D -- no --> E{"L1b: globalKeyword rules<br/>matching (type filter ok)?"}
  E -- yes --> E1[best → ruleCompound] --> Z
  E -- no --> F{"L2: entityType rule<br/>(entity, type)?"}
  F -- yes --> F1[best → ruleEntity] --> Z
  F -- no --> G{"L3: top history category<br/>≥ 2 uses and ≥ 50%?"}
  G -- yes --> G1[category → history<br/>UI shows 'Sugerido pelo histórico'] --> Z
  G -- no --> H[null → uncategorized] --> Z
```

## Learning from corrections

```mermaid
sequenceDiagram
  autonumber
  actor O as Owner
  participant UI as Transaction detail
  participant LW as LedgerWriter
  participant FS as Firestore

  O->>UI: Change category Supermercado → Habitação & Casa
  UI-->>O: Sheet "Guardar como regra?"<br/>• Sempre para Hipermercado A<br/>• Quando a descrição tiver "gas" (editable)<br/>• Só desta vez
  O->>UI: "Quando a descrição tiver" → "garrafa"
  UI->>LW: update(tx, categoryId: home, categorySource: manual)
  LW->>FS: batch: tx · summaries byCategory (−old, +new) · entityStats (−1 supermarket, +1 home)
  UI->>FS: add categoryRules {kind: entityKeyword, entity: hiperA, keyword: "garrafa", category: home, priority: 10, source: learned}
```

- The question also appears for a **new** transaction whose category was chosen by hand, right after it is stored, and only if it has an entity and no rule already gives that category. Closing the sheet is "Só desta vez".
- "Criar regra" on a stored transaction opens the same sheet. Without an entity it offers the keyword only, as a `globalKeyword` rule.
- Suggested keyword: the first word with ≥ 3 letters in the normalised description that is not part of the entity name. The owner can edit it.
- "Sempre para {entidade}" creates or updates the `entityType` rule for (entity, type). A keyword that already has a rule, for the same entity and type, updates it and switches it on again: never two rules for the same thing.
- New rules get priority 10 (`entityKeyword`), 20 (`globalKeyword`) or 50 (`entityType`). Keyword rules have no type filter: the category already limits them.
- `hits` counts how many times a rule decided the category of a stored transaction. It is a statistic: editing or deleting does not lower it. It is written apart from the transaction, so a rule deleted on another device never makes the server refuse the transaction.
- The engine **never re-categorises existing transactions** by itself. When a transaction "Por categorizar" is edited, it shows a suggestion, which is stored only with **Guardar**. Only the Hub's "Aplicar aos por categorizar" (RF-FIN-26) touches old data, and it is logged in `audit/`.

## Rule management (Hub)

| Feature | Behaviour |
|---|---|
| List | By level, in the order the rules count. Search by entity or keyword; filter by category and "Desligadas". Shows `hits` and `lastHitAt`, and warns when the category is archived, because the rule does not count |
| Order | Up and down buttons within the two keyword levels (rewrite `priority` in steps of 10, whole level or nothing). Off while the list is filtered. `entityType` rules have no order: an entity has one for each type |
| Create, edit | Never two rules for the same thing (kind, entity, keyword, type): saving a repeated one opens the one there is, and stores nothing. A new level gives the rule the first priority of that level |
| Delete | For good, after a confirmation, with an entry in `audit/`. The transactions it categorised stay as they are |
| Test | Runs the engine **in memory** over the last 200 transactions with the edited rule and lists "antes → depois". No writes |
| Apply to uncategorised | **Rules only, never the history**, which is a suggestion. Confirmed expenses and income with `categorySource == uncategorized`; never pending, deleted or bridge ones. Lists the changes first and only writes after a confirmation |
| Conflicts | "Testar" warns when another enabled rule of the same level matches the same transactions with a different category |

**Applying** writes one transaction of the ledger at a time, because they share the summary of the month. Each one reads the transaction on the server and gives it the category only if it still has none, updating summaries, `categoryStats` and the version. What another device changed meanwhile stays as it is. The `recategorize` entry in `audit/` is written **first**: if the rules of Firestore refuse it, nothing changes. Stopping or losing the connection halfway leaves what is done correct; applying again finishes the rest. There is no undo for all of them at once.

## Starter rules

[Seed data](../07-seed-data.md#starter-rules-optional) offers 13 optional starter rules (fuel, education, health…). The owner picks them in "Regras iniciais", opened from the categories step of the setup or from Regras.
