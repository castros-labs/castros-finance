# Matriz de rastreabilidade — castros-finance

> Tipos: **U** unitário (domínio, Dart + TS) · **V** vetor partilhado (`castros-hub/contracts/test-vectors`) · **W** widget · **I** integração (emulador) · **G** cenário Gherkin · **M** manual (checklist de release). Cada RF tem pelo menos um caso de teste `TC-FIN-NN` com o mesmo número.

| US | RF | Resumo | Caso de teste | Tipo | Gherkin / vetor |
|---|---|---|---|---|---|
| US-FIN-01 | RF-FIN-01 | Assistente de configuração inicial (app e Hub), por passos | TC-FIN-01 | W+I+G | CFG-01 |
| US-FIN-01 | RF-FIN-02 | Tipos de conta | TC-FIN-02 | I+G | CFG-05 |
| US-FIN-01 | RF-FIN-03 | Saldo e data de abertura por conta | TC-FIN-03 | U+G | CFG-02, CFG-03 |
| US-FIN-01 | RF-FIN-04 | Uma conta com movimentos não pode ser apagada, apenas arquivada (fica oculta nas list… | TC-FIN-04 | I+G | CFG-04 |
| US-FIN-02 | RF-FIN-05 | Métodos de pagamento com kind (cash, debitCard, creditCard, mbway, transfer, directDe… | TC-FIN-05 | I | — |
| US-FIN-03 | RF-FIN-06 | (R4) Posições de abertura | TC-FIN-06 | I | — |
| US-FIN-03 | RF-FIN-07 | Categorias | TC-FIN-07 | I | — |
| US-FIN-03 | RF-FIN-08 | Definições | TC-FIN-08 | M | — |
| US-FIN-04 | RF-FIN-09 | Registo rápido (botão flutuante na app; atalho N no Hub) | TC-FIN-09 | W+G | PNL-03 |
| US-FIN-04 | RF-FIN-10 | Cada gravação é um batch atómico que funciona offline | TC-FIN-10 | U+I+G | PNL-04, PNL-05 |
| US-FIN-04 | RF-FIN-11 | Entidades: criadas automaticamente ao escrever um nome novo | TC-FIN-11 | I | — |
| US-FIN-05 | RF-FIN-12 | Tipos: income, expense, transfer, investment, settlement | TC-FIN-12 | I | — |
| US-FIN-05 | RF-FIN-13 | Transferência de A para B (contas diferentes) | TC-FIN-13 | I | — |
| US-FIN-05 | RF-FIN-14 | Os efeitos de cada tipo em saldos e resumos seguem a matriz de efeitos (as categorias… | TC-FIN-14 | U | — |
| US-FIN-06 | RF-FIN-15 | Numa despesa ou receita, um campo opcional "Por conta de" (terceiro) com partilha | TC-FIN-15 | U+V+G | TER-01, TER-02, TER-03, `finance-third-party-share.json` |
| US-FIN-06 | RF-FIN-16 | Acerto (settlement) com direção in (o terceiro paga-me ou adianta) ou out (eu pago-lh… | TC-FIN-16 | U+G | TER-04, TER-05, TER-08 |
| US-FIN-06 | RF-FIN-17 | Lista de terceiros com saldo (positivo = devem-me; negativo = devo eu) e histórico da… | TC-FIN-17 | I+G | TER-06, TER-07 |
| US-FIN-07 | RF-FIN-18 | Modelos recorrentes (mensais, dia 1–28) de despesas, receitas e transferências, com val… | TC-FIN-18 | U+V+I+G | REC-01…10, PNL-02, `finance-recurring.json` |
| US-FIN-08 | RF-FIN-19 | Editar = um batch que reverte os efeitos antigos e aplica os novos (incluindo a mudan… | TC-FIN-19 | U+G | CC-11 |
| US-FIN-08 | RF-FIN-20 | Eliminar = soft delete (deletedAt) com reversão dos efeitos, entrada em audit/ e opçã… | TC-FIN-20 | U | — |
| US-FIN-08 | RF-FIN-88 | Alterar a categoria ou o "Por conta de" de vários movimentos no Hub, um a um, com "Desfazer" | TC-FIN-88 | U+I+G | PNL-06…08 |
| US-FIN-31 | RF-FIN-77 | Digitalizar fatura no registo rápido (câmara, ficheiro, anexar a uma transação) | TC-FIN-77 | I+M+G | FAT-09, FAT-11 |
| US-FIN-31 | RF-FIN-78 | Leitura do QR fiscal da AT (valor, data, NIF, tipo; NC = reembolso) | TC-FIN-78 | U+V+G | FAT-01, FAT-02, FAT-03, `finance-receipt.json` |
| US-FIN-31 | RF-FIN-79 | Leitura do texto sem QR (total, data, NIF); na dúvida fica vazio | TC-FIN-79 | U+V+G | FAT-04, FAT-05, `finance-receipt.json` |
| US-FIN-31 | RF-FIN-80 | Entidade identificada pelo NIF (sempre recolhido); nome da ficha, nunca o da fatura | TC-FIN-80 | I+G | FAT-06, FAT-08 |
| US-FIN-31 | RF-FIN-81 | O dono confirma sempre; campos marcados "da fatura" | TC-FIN-81 | W+G | FAT-01, FAT-05 |
| US-FIN-31 | RF-FIN-82 | Fatura em PDF no Drive (`Finance/Receipts/{ano}/{mês}/`), partilhada com a garantia | TC-FIN-82 | I+G | FAT-07, FAT-09, FAT-11, FAT-12 |
| US-FIN-31 | RF-FIN-83 | Processamento só no telemóvel; texto lido nunca guardado nem em logs; remover põe no lixo do Drive | TC-FIN-83 | U+M+G | FAT-10, FAT-13 |
| US-FIN-32 | RF-FIN-84 | Página "Entidades" no Hub com pesquisa por nome ou NIF e filtros "Sem NIF" e "Nome parecido" | TC-FIN-84 | W | — |
| US-FIN-32 | RF-FIN-85 | Ficha do comerciante editável; NIF validado e nunca duplicado (mover ou fundir) | TC-FIN-85 | U+W+G | ENT-01, ENT-02 |
| US-FIN-32 | RF-FIN-86 | Renomear atualiza o nome em todos os movimentos (lotes ≤ 500) e nos recorrentes | TC-FIN-86 | I+G | ENT-03 |
| US-FIN-32 | RF-FIN-87 | Fundir entidades: movimentos, estatísticas, NIF, regras e recorrentes passam para a que fica | TC-FIN-87 | I+G | ENT-04…06 |
| US-FIN-09 | RF-FIN-21 | Motor de categorização com a precedência definida em categorization.md | TC-FIN-21 | U+V+G | CAT-01…09, CAT-16, `finance-categorization.json` |
| US-FIN-09 | RF-FIN-22 | Normalização do texto: NFD sem acentos, minúsculas, espaços normalizados | TC-FIN-22 | U+V+G | CAT-01…09, `finance-categorization.json` |
| US-FIN-09 | RF-FIN-23 | Os tipos neutros recebem automaticamente a categoria de sistema | TC-FIN-23 | U+G | CAT-12 |
| US-FIN-10 | RF-FIN-24 | Ao mudar a categoria de um movimento com entidade, a app pergunta | TC-FIN-24 | W+G | CAT-13, CAT-15 |
| US-FIN-10 | RF-FIN-25 | entities/{id}.categoryStats é atualizado com increment em cada gravação, edição (−1 n… | TC-FIN-25 | U | — |
| US-FIN-11 | RF-FIN-26 | Hub — Regras | TC-FIN-26 | I+G | CAT-14, CAT-17, CAT-18 |
| US-FIN-11 | RF-FIN-27 | App — edição rápida | TC-FIN-27 | W | — |
| US-FIN-12 | RF-FIN-28 | accountingMonth de um movimento num cartão é calculado pela regra de credit-card-cycl… | TC-FIN-28 | U+V+G | CC-01…06, `finance-accounting-month.json` |
| US-FIN-12 | RF-FIN-29 | Extratos criados automaticamente (cardStatements/{accountId}_{YYYY-MM}) com período 1… | TC-FIN-29 | U+V+G | CC-05, CC-14, `finance-accounting-month.json`, `finance-card-statements.json` |
| US-FIN-13 | RF-FIN-30 | Um pagamento ou adiantamento (transferência para o cartão) é aplicado ao extrato mais… | TC-FIN-30 | U+V+G | CC-07, CC-08, CC-12, CC-15, `finance-card-statements.json`, `finance-effects.json` |
| US-FIN-13 | RF-FIN-31 | Plafond disponível = limite + saldo (o saldo do cartão é negativo quando há dívida) | TC-FIN-31 | U+G | CC-07 |
| US-FIN-14 | RF-FIN-32 | Estados do extrato | TC-FIN-32 | U+V+G | CC-08, CC-13, `finance-card-statements.json` |
| US-FIN-14 | RF-FIN-33 | Lembrete no dia de pagamento de cada cartão (notificação local): "Extrato {cartão}: {valor} € a pagar" | TC-FIN-33 | I+G | CC-10 |
| US-FIN-14 | RF-FIN-34 | Créditos no cartão | TC-FIN-34 | I+G | CC-09 |
| US-FIN-15 | RF-FIN-35 | roundUpCents = (ceil(valor / passo) × passo − valor) × multiplicador, só em despesas,… | TC-FIN-35 | U+V+G | RU-01…04, RU-06, RU-07, `finance-round-up.json` |
| US-FIN-15 | RF-FIN-36 | A conta é debitada em valor + Round Up; o Round Up é neutro (investimento) e soma às … | TC-FIN-36 | U+G | RU-05 |
| US-FIN-15 | RF-FIN-37 | Interruptor "Sem Round Up" por transação e total de Round Up do mês visível na cartei… | TC-FIN-37 | W+G | RU-07, RU-08 |
| US-FIN-16 | RF-FIN-38 | Ecrã inicial | TC-FIN-38 | W+G | INI-01, INI-02, INI-06…09 |
| US-FIN-16 | RF-FIN-76 | Ecrã inicial como "Hoje": atenção primeiro, mês vs. mês anterior, cartões personalizáveis | TC-FIN-76 | V+W+I+G | INI-01…05, `finance-month-comparison.json` |
| US-FIN-17 | RF-FIN-39 | Widgets do dashboard: saldos e plafonds; rendimentos vs | TC-FIN-39 | I | — |
| US-FIN-17 | RF-FIN-40 | Todos os agregados vêm de summaries/*, cardStatements/* e netWorthSnapshots/*; os det… | TC-FIN-40 | I | — |
| US-FIN-17 | RF-FIN-41 | Drill-down: clicar numa categoria ou num mês abre a lista filtrada de movimentos. | TC-FIN-41 | I+G | PNL-01 |
| US-FIN-17 | RF-FIN-89 | Exportar a lista de movimentos para CSV, pronto para o Excel em português | TC-FIN-89 | U+G | PNL-09 |
| US-FIN-18 | RF-FIN-42 | Património líquido = liquidez + fundo de emergência + ETFs (valor de mercado) + plano… | TC-FIN-42 | U | — |
| US-FIN-18 | RF-FIN-43 | Snapshot mensal gravado na primeira abertura de um mês novo (refere-se ao mês anterio… | TC-FIN-43 | U | — |
| US-FIN-18 | RF-FIN-44 | Objetivos anuais de património, com progresso em € e em %. | TC-FIN-44 | I | — |
| US-FIN-19 | RF-FIN-45 | Trade | TC-FIN-45 | I | — |
| US-FIN-19 | RF-FIN-46 | Um trade (exceto opening) gera uma transação investment na conta da corretora (débito… | TC-FIN-46 | I | — |
| US-FIN-19 | RF-FIN-47 | Posições calculadas pelo custo médio | TC-FIN-47 | U+V | `finance-holdings.json` |
| US-FIN-20 | RF-FIN-48 | A app mantém finance/market.activeTickers com os tickers de quantidade > 0 (RF-HUB-26… | TC-FIN-48 | I | — |
| US-FIN-20 | RF-FIN-49 | Valor de mercado = quantidade × última cotação (quotes/{ticker}), com a data da cotaç… | TC-FIN-49 | I | — |
| US-FIN-21 | RF-FIN-50 | Carteiras do tipo pie, investedCashback e roundUp são planos geridos | TC-FIN-50 | U | — |
| US-FIN-21 | RF-FIN-51 | Cashback investido | TC-FIN-51 | I | — |
| US-FIN-22 | RF-FIN-52 | Lote: série (F), data de subscrição, capital, unidades (opcional), conta de origem | TC-FIN-52 | U | — |
| US-FIN-22 | RF-FIN-53 | Lembrete trimestral por lote, nas datas subscrição + 3, 6, 9… meses. | TC-FIN-53 | U | — |
| US-FIN-22 | RF-FIN-54 | Registo da capitalização | TC-FIN-54 | U | — |
| US-FIN-23 | RF-FIN-55 | Plano PPR com entrega mensal fixa → modelo recorrente pendente (investment da conta à… | TC-FIN-55 | I | — |
| US-FIN-23 | RF-FIN-56 | Lembrete no dia 28 para registar o juro ou atualizar o valor (a app calcula o juro pe… | TC-FIN-56 | I | — |
| US-FIN-23 | RF-FIN-57 | Planos de acompanhamento (trackingOnly | TC-FIN-57 | I | — |
| US-FIN-24 | RF-FIN-58 | Desafio anual com meta configurável (1 000 € por defeito) e carteira de destino (kind | TC-FIN-58 | I | — |
| US-FIN-24 | RF-FIN-59 | Semana *n* = n × meta / 1378; a semana pertence ao mês do *n*-ésimo domingo do ano; o… | TC-FIN-59 | U+V | `finance-challenge.json` |
| US-FIN-24 | RF-FIN-60 | Por mês | TC-FIN-60 | W | — |
| US-FIN-25 | RF-FIN-61 | Entradas | TC-FIN-61 | I | — |
| US-FIN-25 | RF-FIN-62 | Saída | TC-FIN-62 | U+V | `finance-allocation.json` |
| US-FIN-26 | RF-FIN-63 | Campos: produto, loja, data de compra, prazo em meses (36 por defeito, editável: ex | TC-FIN-63 | I | — |
| US-FIN-26 | RF-FIN-64 | expiresOn = data de compra + prazo (fim de mês ajustado) | TC-FIN-64 | U | — |
| US-FIN-26 | RF-FIN-65 | A checkbox "Anexar fatura" pede o ficheiro (câmara ou ficheiro) e envia-o pela fila d… | TC-FIN-65 | I | — |
| US-FIN-26 | RF-FIN-66 | No registo de uma despesa, a opção "Tem garantia" cria a garantia pré-preenchida (pro… | TC-FIN-66 | I | — |
| US-FIN-27 | RF-FIN-67 | Veículos com nome, proprietário (self / other) e matrícula opcional. | TC-FIN-67 | I | — |
| US-FIN-27 | RF-FIN-68 | Prazos por veículo | TC-FIN-68 | I | — |
| US-FIN-27 | RF-FIN-69 | "Marcar como pago/feito" | TC-FIN-69 | U | — |
| US-FIN-27 | RF-FIN-70 | Contagem regressiva no dashboard a partir dos 90 dias; notificações aos 30, 15 e 7 di… | TC-FIN-70 | I | — |
| US-FIN-28 | RF-FIN-71 | Catálogo de alertas da Finance (ver warranties-vehicles-alerts.md) | TC-FIN-71 | I | — |
| US-FIN-29 | RF-FIN-72 | Caixa da ponte (app: Pendentes; Hub: Ponte) | TC-FIN-72 | I+V+G | PON-01…04, PON-06…10; `finance-bridge.json` |
| US-FIN-29 | RF-FIN-73 | Mapeamento fundingKey → conta nas definições (finance/main.fundingKeyMap) | TC-FIN-73 | I+V+G | PON-01, PON-05, PON-11, PON-12; `finance-bridge.json` |
| US-FIN-30 | RF-FIN-74 | Biometria obrigatória (com o PIN/padrão do dispositivo como alternativa) ao abrir a a… | TC-FIN-74 | M | — |
| US-FIN-30 | RF-FIN-75 | FLAG_SECURE sempre ativo (sem screenshots nem gravação, conteúdo oculto nas apps rece… | TC-FIN-75 | M | — |

## Cobertura dos RNF globais relevantes

| RNF | Como é verificado nesta app |
|---|---|
| RNF-03 (≤ 3 toques, < 10 s) | Widget test TC-FIN-09 + teste cronometrado manual |
| RNF-04 (arranque < 2 s) | `flutter run --profile` num dispositivo de gama média (checklist de release) |
| RNF-07 (offline-first) | Testes I em modo offline do emulador: TC-FIN-10, 18, 19, 20, 77, 82 |
| RNF-10 (cêntimos inteiros) | Tipos `Money`/`Micros` no domínio; lint proíbe `double` em `domain/ledger` |
| RNF-15 (biometria + FLAG_SECURE) | TC-FIN-74, TC-FIN-75 |
| RNF-23 (cobertura ≥ 80% no domínio) | Job `ci` (limite de cobertura) |
| RNF-24 (fronteiras) | `import_lint` no job `ci` |
| RNF-25 (contratos) | Modelos gerados + `git diff --exit-code` |
