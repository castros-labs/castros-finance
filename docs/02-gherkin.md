# Critérios de aceitação em Gherkin

> Apenas para os fluxos críticos com regras de negócio complexas (decisão da Fase 1): **ciclo do cartão de crédito**, **categorização** e **Round Up**. A leitura do QR está em `castros-tech` / `castros-test`. Os valores coincidem com os vetores em `castros-hub/contracts/test-vectors/`. Os IDs dos cenários aparecem na [matriz de rastreabilidade](03-traceability.md).

## Funcionalidade: Ciclo do cartão de crédito (fecho a 15, pagamento a 16)

```gherkin
# language: pt
Funcionalidade: Imputação das compras com cartão ao mês do pagamento do extrato
  Para que os relatórios mensais reflitam quando o dinheiro sai
  Como dono
  Quero que as compras com cartão contem no mês em que pago o extrato

  Contexto:
    Dado o cartão "Cartão B" com limite de 1 000,00 €, dia de fecho 15 e dia de pagamento 16
    E a conta à ordem "Multibanco" definida como conta de pagamento do cartão

  Esquema do Cenário: CC-01 a CC-04 — mês de imputação
    Quando registo uma despesa de 10,00 € no cartão com data <data>
    Então a transação fica com transactionDate <data>
    E o mês de imputação é <mês>
    E a despesa entra no extrato "<extrato>"

    Exemplos:
      | data       | mês     | extrato         |
      | 2026-01-15 | 2026-01 | CartaoB_2026-01 |
      | 2026-01-16 | 2026-02 | CartaoB_2026-02 |
      | 2025-12-18 | 2026-01 | CartaoB_2026-01 |
      | 2026-12-31 | 2027-01 | CartaoB_2027-01 |

  Cenário: CC-05 — período do extrato
    Quando consulto o extrato "CartaoB_2026-01"
    Então o período começa a 2025-12-16 e termina a 2026-01-15

  Cenário: CC-06 — conta que não é cartão usa o mês da data
    Quando registo uma despesa de 10,00 € na conta "Multibanco" com data 2026-01-16
    Então o mês de imputação é 2026-01

  Cenário: CC-07 — adiantamento a meio do ciclo liberta plafond
    Dado que o extrato aberto "CartaoB_2026-02" tem 300,00 € em despesas
    Quando registo uma transferência de 200,00 € de "Multibanco" para "Cartão B" a 2026-01-25
    Então o extrato "CartaoB_2026-02" fica com 100,00 € em dívida
    E o plafond disponível do cartão aumenta 200,00 €
    E a transferência tem a categoria "Pagamento de Cartão"
    E não conta em "Rendimentos vs. Gastos"

  Cenário: CC-08 — pagamento aplicado primeiro ao extrato fechado mais antigo
    Dado o extrato fechado "CartaoB_2026-01" com 250,00 € em dívida
    E o extrato aberto "CartaoB_2026-02" com 80,00 € em dívida
    Quando registo um pagamento de 300,00 € a 2026-01-16
    Então o extrato "CartaoB_2026-01" fica "pago"
    E o extrato "CartaoB_2026-02" fica com 30,00 € em dívida

  Cenário: CC-09 — cashback reduz a dívida e conta como rendimento
    Quando registo uma receita de 10,00 € no cartão "Cartão A" com a categoria "Cashback & Juros" a 2026-01-16
    Então a dívida do cartão diminui 10,00 €
    E o total líquido do extrato "CartaoA_2026-02" diminui 10,00 €
    E os rendimentos de 2026-02 aumentam 10,00 €

  Cenário: CC-10 — lembrete do dia 16 só quando há valor em dívida
    Dado o extrato "CartaoB_2026-01" fechado com 250,00 € em dívida
    Quando chega o dia 2026-01-16
    Então recebo a notificação local "Extrato Cartão B: 250,00 € a pagar"
    Mas se o extrato já estivesse pago por adiantamento, não receberia notificação

  Cenário: CC-11 — editar a data move a despesa de extrato
    Dado uma despesa de 43,74 € no cartão com data 2026-01-15
    Quando altero a data para 2026-01-16
    Então o total do extrato "CartaoB_2026-01" diminui 43,74 €
    E o total do extrato "CartaoB_2026-02" aumenta 43,74 €
    E os resumos de 2026-01 e 2026-02 são atualizados no mesmo batch
```

## Funcionalidade: Categorização automática

```gherkin
# language: pt
Funcionalidade: Categoria automática ao registar um movimento
  Como dono
  Quero que a categoria seja escolhida automaticamente com regras e histórico
  Para registar depressa e com consistência

  Contexto:
    Dadas as regras ativas:
      | id  | tipo de regra   | entidade | palavra-chave | tipo movimento | categoria          | prioridade |
      | r01 | entidade+chave  | Hipermercado A   | gasolina      |                | Veículos           | 10         |
      | r02 | entidade+chave  | Loja Online A   | assinatura    |                | Subscrições & Telecom | 10      |
      | r03 | chave global    |          | gasóleo       |                | Veículos           | 20         |
      | r04 | chave global    |          | devolução     | receita        | Devoluções         | 20         |
      | r06 | entidade+tipo   | Hipermercado A   |               | despesa        | Supermercado       | 50         |
      | r07 | entidade+tipo   | Loja Online A   |               | despesa        | Compras & Roupa    | 50         |
    E a regra desativada "r11" (chave global "bilhete" → Jogos & Lazer)
    E o histórico da entidade "Restaurante A": Restauração 5 vezes, Supermercado 1 vez

  Esquema do Cenário: CAT-01 a CAT-09 — precedência das regras
    Quando registo um(a) <tipo> com a entidade "<entidade>" e a descrição "<descrição>"
    Então a categoria sugerida é "<categoria>"
    E a origem da categoria é <origem>

    Exemplos:
      | tipo    | entidade  | descrição          | categoria             | origem        |
      | despesa | Hipermercado A    | Compras            | Supermercado          | ruleEntity    |
      | despesa | Hipermercado A    | Gasolina 95        | Veículos              | ruleCompound  |
      | despesa | Hipermercado A    | GASOLÍNA           | Veículos              | ruleCompound  |
      | despesa | Hipermercado A    | megasolina         | Supermercado          | ruleEntity    |
      | despesa | Loja Online A    | Assinatura anual | Subscrições & Telecom | ruleCompound  |
      | despesa | Posto B      | Gasóleo            | Veículos              | ruleCompound  |
      | receita | Loja Online A    | Devolução sapatilhas | Devoluções          | ruleCompound  |
      | despesa | Loja Online A    | Portes devolução   | Compras & Roupa       | ruleEntity    |
      | despesa | Nova Loja | Bilhete de cinema       | (Por categorizar)     | uncategorized |

  Cenário: CAT-10 — histórico como sugestão destacada
    Quando registo uma despesa com a entidade "Restaurante A" e a descrição "Almoço"
    Então a categoria é "Restauração" com a origem history
    E o formulário mostra a etiqueta "Sugerido pelo histórico"

  Cenário: CAT-11 — histórico insuficiente não sugere
    Dado o histórico da entidade "Loja C": Compras & Roupa 1 vez, Tecnologia 1 vez
    Quando registo uma despesa com a entidade "Loja C"
    Então a categoria fica "Por categorizar"

  Cenário: CAT-12 — tipos neutros recebem a categoria de sistema
    Quando registo uma transferência de "Multibanco" para o cartão "Cartão B"
    Então a categoria é "Pagamento de Cartão" e não é avaliada nenhuma regra

  Cenário: CAT-13 — correção cria uma regra aprendida
    Dado uma despesa "Hipermercado A · Gás garrafa" categorizada como "Supermercado"
    Quando mudo a categoria para "Habitação & Casa"
    E escolho "Quando a descrição tiver…" e troco a palavra sugerida "gas" por "garrafa"
    Então é criada a regra entidade+chave (Hipermercado A, "garrafa") → Habitação & Casa com origem learned
    E as estatísticas da entidade ficam Supermercado −1 e Habitação & Casa +1
    E a próxima despesa "Hipermercado A · Garrafa gás" é categorizada como "Habitação & Casa"

  Cenário: CAT-14 — testar regras no Hub não altera dados
    Quando crio uma regra nova no Hub e carrego em "Testar"
    Então vejo quantos dos últimos 200 movimentos mudariam de categoria
    E nenhum documento é escrito no Firestore
```

## Funcionalidade: Round Up

```gherkin
# language: pt
Funcionalidade: Espelho do Round Up das corretoras
  Como dono
  Quero que as despesas pagas com os cartões das corretoras calculem o arredondamento
  Para acompanhar o valor investido automaticamente

  Contexto:
    Dado o método de pagamento "Cartão Corretora A" da conta "Corretora A" com Round Up ativo (passo 1,00 €, ×1)
    E a carteira de destino "Round Up Corretora A"

  Esquema do Cenário: RU-01 a RU-04 — cálculo
    Quando registo uma despesa de <valor> com o "Cartão Corretora A"
    Então o Round Up é <roundup>
    E a conta "Corretora A" é debitada em <débito>

    Exemplos:
      | valor   | roundup | débito  |
      | 6,20 €  | 0,80 €  | 7,00 €  |
      | 10,00 € | 0,00 €  | 10,00 € |
      | 0,01 €  | 0,99 €  | 1,00 €  |
      | 43,74 € | 0,26 €  | 44,00 € |

  Cenário: RU-05 — o Round Up é neutro
    Quando registo uma despesa de 6,20 € com o "Cartão Corretora A" em 2026-03
    Então os gastos de 2026-03 aumentam 6,20 €
    E o Round Up de 2026-03 aumenta 0,80 €
    E as contribuições da carteira "Round Up Corretora A" aumentam 0,80 €

  Cenário: RU-06 — nunca em receitas, transferências ou levantamentos
    Quando registo uma receita de 14,99 € na conta "Corretora A"
    Ou um levantamento de 50,00 € da conta "Corretora A" para "Numerário"
    Então o Round Up é 0,00 €

  Cenário: RU-07 — desativar pontualmente
    Quando registo uma despesa de 6,20 € com o "Cartão Corretora A" e ligo "Sem Round Up"
    Então o Round Up é 0,00 €
    E a conta é debitada em 6,20 €

  Cenário: RU-08 — editar o valor recalcula
    Dado uma despesa de 6,20 € com Round Up de 0,80 €
    Quando altero o valor para 6,75 €
    Então o Round Up passa a 0,25 €
    E a carteira "Round Up Corretora A" fica com −0,55 € de contribuição face ao valor anterior
```
