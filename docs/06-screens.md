# Screens — app and Hub Finance module

> UI language PT-PT, formats `1 234,56 €` and `dd/MM/yyyy`, light/dark/system theme. Finance accent colour: **emerald** (Hub module switcher).

## App navigation (Android)

```mermaid
flowchart TB
  L[Biometric lock] --> HOME
  subgraph nav["Bottom navigation"]
    HOME["Início"]
    MOV["Movimentos"]
    PAT["Património"]
    MORE["Mais"]
  end
  FAB(("＋ Registo rápido")) --> QA["Quick add sheet"]
  HOME --> FAB
  MOV --> FAB
  HOME --> PEND["Pendentes<br/>recorrentes · ponte · extratos"]
  HOME --> LIST["Movimentos filtrados"]
  MOV --> TXD["Detalhe do movimento<br/>editar · categoria · regra"]
  MOV --> FILT["Filtros: mês · conta · categoria · terceiro"]
  PAT --> NW["Património líquido"]
  PAT --> INV["Investimentos<br/>carteiras · trades · posições"]
  PAT --> SAV["Poupança<br/>CA (lotes) · PPR"]
  PAT --> CH["Desafio"]
  PAT --> CALC["Calculadora"]
  MORE --> ACC["Contas e cartões<br/>extratos · plafond"]
  MORE --> WAR["Garantias"]
  MORE --> VEH["Veículos"]
  MORE --> TP["Terceiros"]
  MORE --> RUL["Regras (edição rápida)"]
  MORE --> SET["Definições<br/>métodos · categorias · buffers · alertas · segurança"]
  MORE --> FUND["Contas do castro's tech"]
```

## Quick add (≤ 3 taps)

| Step | Interaction | Defaults |
|---|---|---|
| 1 | Tap **＋**. The numeric keypad has focus; type the amount | Type `Despesa` (switch to Receita / Transferência at the top) |
| 2 | Tap an entity in **Recentes** (or type to search/create) | Category chip from the engine, with its origin ("regra" or "Sugerido pelo histórico"); payment method = default; date = today |
| 3 | Tap **Guardar**, always in sight above the keyboard | — |
| optional | **Digitalizar fatura** (camera icon next to the amount): document scanner → amount, date and entity filled from the AT QR or the text, marked "da fatura" → **Guardar**. Also "Escolher ficheiro" ([receipt-scan](04-domain/receipt-scan.md)). "Fatura anexada" shows that the PDF goes to Drive; its ✕ keeps only the fields | Only in a new expense or income. Fields that cannot be read stay empty; one line says why the QR was not used |
| optional | "Mais detalhes": description, date, method, "Por conta de" (third party + 100%, 50/50, or "Outro" in percentage or euros, with the result of the split), "Tem garantia", "Sem Round Up", notes | — |

"Mais detalhes" opens by itself when something required is missing (no default method) or the part of a third party is not possible. If a field is wrong, **Guardar** scrolls to it. Once the owner picks a category by hand, the engine stops changing it. If that category has no rule yet, "Guardar como regra?" appears after the transaction is stored. A transfer has no entity and shows all its fields.

Feedback: a snackbar "Guardado · Supermercado · −43,74 €" with **Desfazer**, plus a "sincronização pendente" dot while offline. A transaction with a receipt still in the upload queue shows "Fatura pendente".

## Screen inventory (app)

| Screen | Main content | Requirements |
|---|---|---|
| Início ("Hoje") | **Atenção** first (at most 3 pending items with "Ver todos", statements to pay in one line per card, the money of the repairs in one line, the next 7 days), quick add, "Disponível" and balances carousel, month card vs. the same day last month with the top 3 categories, Round Up. On top, an eye button hides the amounts and "Personalizar Início" hides or reorders the cards, except Atenção. Every figure opens the filtered list | RF-FIN-38, 76 |
| Movimentos | Month list grouped by day, totals, search, filters (kind, account, category, third party, "Com Round Up"); a shared transaction shows the person and their part; the entity is the title and the description, when different, comes below; "(sugerida)" next to a category from the history, a warning icon for uncategorised | RF-FIN-12…20 |
| Detalhe do movimento | All fields, category change → "Guardar como regra?"; receipt: "Ver fatura" (opens Drive), "Anexar fatura", "Remover fatura", "Fatura pendente" with the reason. One that comes from castro's tech is read-only, with "Mudar conta" | RF-FIN-19, 24, 73, 77, 82, 83 |
| Pendentes | On Início and on a page of its own. Each recurring item has **Confirmar** (1 tap; "Confirmar…" opens the transaction when the amount varies) and **Saltar**, both with "Desfazer". Tapping the row opens it to change the amount or the date. Section "castro's tech": **Confirmar** (1 tap; "Confirmar…" asks for the account) and **Ignorar**, which asks first; tapping the row chooses another account. Without a connection its buttons are off, with the reason | RF-FIN-18, 72 |
| Contas do castro's tech | In Mais. Each funding source with its account, "Por escolher" or archived; tapping changes it | RF-FIN-73 |
| Recorrentes | In Mais. Next day, amount and how many are left; "Por rever" first, stopped ones apart. Each one opens its history, with Editar, Parar / Voltar a repetir and Apagar. The form has the fields of a transaction plus "Dia do mês", "O valor varia", "Começa em" and "Termina em" | RF-FIN-18 |
| Contas e cartões | Balances. A card opens its own page: debt, available limit with a warning above 80%, statements (em curso / por pagar / pago) and "Pagar cartão", which opens the transfer already filled in. A statement shows its period, amounts, transactions and payments | RF-FIN-28…34 |
| Investimentos | Portfolios, positions (qty, average cost, value, gain), trades, managed plans "Atualizar valor" | RF-FIN-45…51 |
| Poupança | CA lots (capital vs interest, next capitalisation), PPR (invested vs value), Familiar A / Familiar B checklists | RF-FIN-52…57 |
| Desafio | 12 months with target, done, accumulated, value, P/L | RF-FIN-58…60 |
| Calculadora | Accounts vs buffers, commitments, available / deficit | RF-FIN-61…62 |
| Garantias | List by status (Falta pouco first), detail with invoice | RF-FIN-63…66 |
| Veículos | Vehicles with countdown chips, "Marcar como feito" | RF-FIN-67…70 |
| Terceiros | People with "Deve-me", "Devo" or "Contas certas". Each one opens the balance, the history and "Registar acerto" ("Recebi" or "Paguei", filled in with what is left to settle, showing the balance after it). A settlement in Movimentos opens this form | RF-FIN-15…17 |
| Regras | Search, enable/disable, uses of each rule; "Regras iniciais" with checkboxes; "Criar regra" on a transaction | RF-FIN-24, 27 |
| Definições | Payment methods (Round Up), categories, buffers, alerts, net worth goals, security | RF-FIN-05, 07, 08 |
| Configuração inicial | Wizard (accounts → cards → methods → categories → buffers → [R4] positions…) | RF-FIN-01…08 |

## Hub — Finance module

> **State:** Dashboard, Movimentos, Contas, Recorrentes, Terceiros, Entidades and Definições (payment methods, categories, rules and the setup wizard) exist ([castros-hub](https://github.com/castros-labs/castros-hub) `src/features/finance/`). The other pages come with their releases.

```mermaid
flowchart LR
  D["Dashboard"] --- M["Movimentos<br/>(list, bulk edit, CSV export)"]
  D --- C["Contas & Cartões<br/>(statements)"]
  R["Regras<br/>(full management, Testar, Aplicar)"]
  D --- I["Investimentos"]
  D --- P["Poupança (CA, PPR)"]
  D --- DC["Desafio & Calculadora"]
  D --- G["Garantias"]
  D --- V["Veículos"]
  D --- T["Terceiros"]
  D --- RC["Recorrentes"]
  D --- E["Entidades<br/>(ficha do comerciante)"]
  D --- B["Ponte<br/>(multi-select confirm)"]
  D --- S["Definições<br/>(métodos, categorias, configuração inicial)"]
  S --- R
```

| Page | Hub-only capabilities (beyond the app) |
|---|---|
| Dashboard | All widgets of [net-worth-and-dashboards](04-domain/net-worth-and-dashboards.md#hub-finance-dashboard), month picker, drill-down with filters kept in the URL. Every chart also has its numbers in a table |
| Movimentos | List by day, like the app. **"Selecionar"** changes the category or "Por conta de" of many confirmed expenses and incomes: a summary first, then one at a time with progress, "Parar" and "Desfazer" (RF-FIN-88). **"Exportar CSV"** downloads what the list shows, or the selected ones (RF-FIN-89). Filters of the app (type, account, category, third party, Round Up) in the URL; the text of the search is not, because it can be personal. Other lists by address: a card statement, a recurring transaction, a third party, pendings, a category over the year. The detail opens over the list, with what can be done to it. A pending whose amount varies opens the form first |
| Contas | Accounts and cards with their balance, in the owner's order (up and down buttons), the archived ones apart. An account: balance, opening, buffer, its methods, its transactions of the month. A card: debt, available, a warning from 80% of the limit, every statement and "Pagar cartão". Create, edit, archive (asks when there is a balance) and delete (only unused). Without a connection it only reads |
| Definições | Links to what is seldom changed: **Métodos de pagamento** (order, default, Round Up), **Categorias** (by group, with icon and order), **Regras** and **Configuração inicial**, the 5 steps of the app. "Regras iniciais" opens from the categories step and from Regras |
| Regras | Under Definições. Full CRUD, order with up and down buttons, **Testar** on the last 200, **Aplicar aos por categorizar**. "Criar regra" on a transaction and on the ficha of an entity; "Guardar como regra?" after recording one with a category chosen by hand |
| Recorrentes | As in the app: "Por rever" first, the active ones by next date, the stopped ones apart; history, Editar, Parar / Voltar a repetir and Apagar. "Repetir todos os meses" on the detail of a transaction. The Hub also creates the months that are missing, when it opens with a connection |
| Terceiros | As in the app: balance, history, opening balance, archive and delete. "Registar acerto" has an address of its own, and a settlement is edited, deleted and undone like any transaction |
| Ponte | Multi-select confirm, funding-key mapping inline |
| Entidades | List with search by name or NIF, filters "Sem NIF" and "Nome parecido"; **ficha do comerciante**: name, legal name, NIFs (check digit, never duplicated: move or merge), default payment method, notes, the entity's rules (read only), the total and the transactions of the last 12 months; rename (updates every transaction) and merge, after a summary (RF-FIN-84…87). Without a connection it only reads. The detail of a transaction links to the ficha |
| Movimentos | "Novo movimento" (or `N`): amount, merchant, Enter. "Pagar cartão" on a statement, with the oldest debt. Edit, delete, confirm and skip from the detail, with "Desfazer" for 10 s. Only with a connection. The detail also has the receipt: "Anexar fatura" (drop or choose a PDF or photographs, then "Enviar para o Google Drive"), "Ver fatura" and "Remover fatura", without scanning or reading (RF-FIN-77, 82, 83) |
| Garantias | Drag-and-drop invoice upload (through the PWA queue) |

Keyboard shortcuts in the Hub: `N` new transaction, `/` search, `G D` dashboard, `G M` movimentos. They do nothing while typing or with a dialog open.
