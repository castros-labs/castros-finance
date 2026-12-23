# Seed data

> Created in onboarding (RF-FIN-01, RF-FIN-07). Category IDs are **stable slugs** used by the shared test vectors. Labels are PT-PT and editable. No real balances or personal data are part of the seed.

## Categories (23)

> Source: [`contracts/seed/finance-categories.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/seed/finance-categories.json) in castros-hub, generated into `financeCategoriesSeed`. Change it there, then this table. Creating them needs a connection: the app first asks the server which ones exist, so a renamed category never gets its old name back.

| ID | Label (PT-PT) | Group | Kind | System |
|---|---|---|---|---|
| `supermarket` | Supermercado | essentials | expense | |
| `vehicles` | Veículos | essentials | expense | |
| `home` | Habitação & Casa | essentials | expense | |
| `education` | Educação | essentials | expense | |
| `healthSport` | Saúde & Desporto | essentials | expense | |
| `subscriptions` | Subscrições & Telecom | essentials | expense | |
| `restaurants` | Restauração | lifestyle | expense | |
| `shopping` | Compras & Roupa | lifestyle | expense | |
| `technology` | Tecnologia | lifestyle | expense | |
| `gamesLeisure` | Jogos & Lazer | lifestyle | expense | |
| `personalCare` | Cuidados Pessoais | lifestyle | expense | |
| `pets` | Animais | lifestyle | expense | |
| `gifts` | Prendas | lifestyle | expense | |
| `secondHand` | Segunda Mão | activities | **activity** (both directions) | |
| `salary` | Salário | income | income | |
| `cashbackInterest` | Cashback & Juros | income | income | |
| `refunds` | Devoluções | income | income | |
| `giftsReceived` | Prendas Recebidas | income | income | |
| `transfer` | Transferência | neutral | neutral | ✔ |
| `cardPayment` | Pagamento de Cartão | neutral | neutral | ✔ |
| `investment` | Investimento | neutral | neutral | ✔ |
| `thirdPartySettlement` | Acerto Terceiros | neutral | neutral | ✔ |
| `castrosTech` | Castro's Tech | neutral | neutral | ✔ |

## Starter rules (optional)

A list with checkboxes, opened from the categories step of the setup or from Regras (all `source: manual`, `priority: 20`, editable later). The documents are in [`finance-category-rules.json`](https://github.com/castros-labs/castros-hub/blob/main/contracts/seed/finance-category-rules.json), with fixed IDs: adding them twice creates nothing twice, and a rule the owner changed stays as it is. Only **generic global keywords** are seeded. Rules tied to specific merchants (entity + type, entity + keyword) are created by the owner or learned from corrections, so no brand names live in the repository.

| Kind | Keyword | Type filter | Category |
|---|---|---|---|
| globalKeyword | gasolina | — | vehicles |
| globalKeyword | gasóleo | — | vehicles |
| globalKeyword | portagem | — | vehicles |
| globalKeyword | estacionamento | — | vehicles |
| globalKeyword | propina | — | education |
| globalKeyword | farmácia | expense | healthSport |
| globalKeyword | ginásio | expense | healthSport |
| globalKeyword | renda | expense | home |
| globalKeyword | eletricidade | expense | home |
| globalKeyword | assinatura | expense | subscriptions |
| globalKeyword | devolução | income | refunds |
| globalKeyword | cashback | income | cashbackInterest |
| globalKeyword | salário | income | salary |

Keywords match case-insensitively, without accents, at the start of a word (a prefix such as `gasol` also matches "Gasóleo"). See [categorisation](04-domain/categorization.md#precedence).

## Default settings

| Setting | Default | Where |
|---|---|---|
| Card closing / payment day | 15 / 16 | `accounts/{card}.creditCard` |
| Card reminder day | 16 | `finance/main.alerts.cardReminderDay` |
| PPR reminder day | 28 | `finance/main.alerts.pprReminderDay` |
| Warranty alert | 30 days before | `finance/main.alerts.warrantyDays` |
| Vehicle alerts | 30, 15, 7 days; countdown from 90 | `finance/main.alerts` |
| Warranty length | 36 months | form default |
| Operational buffer | 500,00 € (per account where set) | `accounts/{id}.operationalBufferCents` |
| Desafio goal | 1 000,00 € | `challenges/{year}.annualGoalCents` |
| Round Up | step 1 €, ×1 | `paymentMethods/{id}.roundUp` |
| Biometric re-lock | 2 min in background | app constant |
| Notification time | 09:00 Europe/Lisbon | app constant |
