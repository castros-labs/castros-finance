# Critérios de aceitação em Gherkin

> Apenas para os fluxos críticos com regras de negócio complexas (decisão da Fase 1): **ciclo do cartão de crédito**, **categorização**, **Round Up**, **terceiros e acertos**, **recorrentes**, **ecrã inicial**, **painel do Hub**, **contas e configuração inicial no Hub**, **digitalização de faturas**, **ficha do comerciante** e **dinheiro das reparações**. A leitura do QR está em `castros-tech` / `castros-test`. Os valores coincidem com os vetores em `castros-hub/contracts/test-vectors/`. Os IDs dos cenários aparecem na [matriz de rastreabilidade](03-traceability.md).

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

  Cenário: CC-10 — lembrete do dia de pagamento só quando há valor em dívida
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

  Cenário: CC-12 — eliminar um pagamento repõe os extratos
    Dado um pagamento de 300,00 € distribuído por "CartaoB_2026-01" (250,00 €) e "CartaoB_2026-02" (50,00 €)
    Quando elimino o pagamento
    Então o extrato "CartaoB_2026-01" volta a "fechado" com 250,00 € em dívida
    E o extrato "CartaoB_2026-02" volta a ter 80,00 € em dívida
    Mas se carregar em "Desfazer", os dois voltam ao que estavam depois do pagamento

  Cenário: CC-13 — devolução num extrato já pago abate no seguinte
    Dado o extrato "CartaoB_2026-01" pago com 250,00 €
    E o extrato aberto "CartaoB_2026-02" com 80,00 € em dívida
    Quando registo uma devolução de 40,00 € no cartão com data 2026-01-12
    Então o extrato "CartaoB_2026-01" continua "pago"
    E o extrato "CartaoB_2026-02" fica com 40,00 € em dívida

  Cenário: CC-14 — a dívida inicial entra no extrato da data de abertura
    Quando crio o cartão "Cartão C" (fecho 15, pagamento 16) com 250,00 € de dívida a 2026-12-23
    Então o extrato "CartaoC_2027-01" fica com 250,00 € em dívida
    E se corrigir a data de abertura para 2026-12-10, a dívida passa para o extrato "CartaoC_2026-12"

  Cenário: CC-15 — não se transfere dinheiro a partir de um cartão
    Quando registo uma transferência com origem no cartão "Cartão B"
    Então a app recusa e explica porquê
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

  Cenário: CAT-15 — escolher a categoria à mão num registo novo
    Quando registo uma despesa com a entidade nova "Nova Loja" e escolho a categoria "Tecnologia"
    Então o movimento fica gravado antes de a app perguntar "Guardar como regra?"
    E ao escolher "Sempre para Nova Loja" é criada a regra entidade+tipo (Nova Loja, despesa) → Tecnologia com origem learned

  Cenário: CAT-16 — uma regra não dá uma categoria que não serve
    Quando registo uma receita com a entidade "Hipermercado A" e a descrição "Gasolina devolvida"
    Então a categoria fica "Por categorizar"

  Cenário: CAT-17 — aplicar as regras aos movimentos por categorizar
    Dado 3 despesas confirmadas "Por categorizar": 2 que uma regra apanha e 1 em que só o histórico sugere uma categoria
    Quando abro "Aplicar aos por categorizar" no Hub
    Então vejo os 2 movimentos com a categoria e a regra de cada um, e que fica 1 por categorizar
    E nada é gravado antes de eu confirmar
    Quando confirmo
    Então só esses 2 mudam de categoria, os saldos ficam iguais e os resumos do mês são atualizados
    E o registo de auditoria tem uma entrada, sem nomes nem valores

  Cenário: CAT-18 — mudar a ordem das regras no Hub
    Dado as regras "gas" → Habitação & Casa e "gasol" → Veículos, por esta ordem, para qualquer comerciante
    Quando subo a regra "gasol" no Hub
    Então a próxima despesa com a descrição "Gasóleo" é categorizada como "Veículos", no Hub e na app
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

## Funcionalidade: Terceiros e acertos

```gherkin
# language: pt
Funcionalidade: Dividir movimentos com outras pessoas e acertar contas
  Para que o dinheiro dos outros não conte como gasto meu
  Como dono
  Quero saber quanto cada pessoa me deve ou quanto lhe devo

  Contexto:
    Dado a conta "Multibanco"
    E a pessoa "Familiar A" com as contas certas

  Esquema do Cenário: TER-01 — a parte da outra pessoa
    Quando registo uma despesa de <valor> € por conta do "Familiar A" com a partilha <partilha>
    Então os gastos do mês sobem <gasto> €
    E o "Familiar A" deve-me <parte> €
    E a conta "Multibanco" desce <valor> €

    Exemplos:
      | valor | partilha | gasto | parte |
      | 40,00 | 100%     | 0,00  | 40,00 |
      | 40,00 | 50/50    | 20,00 | 20,00 |
      | 40,00 | 13,50 €  | 26,50 | 13,50 |

  Cenário: TER-02 — mudar o valor de um movimento partilhado
    Dado uma despesa de 40,00 € com 13,50 € por conta do "Familiar A"
    Quando altero o valor para 60,00 €
    Então a parte continua em 13,50 €
    Mas com a partilha 50/50 a parte passava para 30,00 €

  Cenário: TER-03 — a parte não pode passar do movimento
    Dado uma despesa de 40,00 € com 13,50 € por conta do "Familiar A"
    Quando altero o valor para 10,00 €
    Então a alteração é recusada
    E a despesa e o saldo ficam como estavam

  Cenário: TER-04 — acertar contas
    Dado que o "Familiar A" me deve 60,00 €
    Quando abro "Registar acerto"
    Então o acerto vem preenchido com "Recebi" e 60,00 €
    E, depois de guardar, as contas com o "Familiar A" ficam certas
    E os rendimentos e os gastos do mês não mudam

  Cenário: TER-05 — um adiantamento fica como crédito
    Quando registo que recebi 300,00 € do "Familiar A"
    Então devo 300,00 € ao "Familiar A"
    E a conta sobe 300,00 €

  Cenário: TER-06 — arquivar só com as contas certas
    Dado que o "Familiar A" me deve 20,00 €
    Quando tento arquivar o "Familiar A"
    Então a app recusa e explica porquê

  Cenário: TER-07 — corrigir o saldo inicial
    Dado o "Familiar B" com saldo inicial de 25,00 € que lhe devo
    E uma despesa de 40,00 € 50/50 com o "Familiar B"
    Quando corrijo o saldo inicial para 35,00 €
    Então devo 15,00 € ao "Familiar B"

  Cenário: TER-08 — registar um acerto no Hub
    Dado que o "Familiar A" me deve 60,00 €
    Quando registo no Hub que recebi 50,00 € do "Familiar A"
    Então a app e o Hub mostram que o "Familiar A" me deve 10,00 €
    E "Desfazer" volta a pôr a dívida em 60,00 €
```

## Funcionalidade: Digitalizar a fatura

```gherkin
# language: pt
Funcionalidade: Digitalizar a fatura e preencher a despesa
  Para registar mais depressa e guardar a fatura
  Como dono
  Quero que a app leia a fatura e preencha a despesa, sem gravar nada sozinha

  Contexto:
    Dado que hoje é 2026-12-21
    E a entidade "Loja A" com o NIF 501000003 e a categoria "Supermercado"

  Cenário: FAT-01 — o QR fiscal preenche tudo e a entidade é reconhecida
    Quando digitalizo uma fatura cujo QR tem "A:501000003", "D:FS", "F:20261215" e "O:12.40"
    Então o valor fica 12,40 €, a data 2026-12-15 e a entidade "Loja A"
    E a categoria sugerida é "Supermercado"
    E nada é gravado até eu tocar em "Guardar"

  Cenário: FAT-02 — uma nota de crédito passa a reembolso
    Quando digitalizo uma fatura cujo QR tem "D:NC" e "O:25.00"
    Então é proposta uma receita de 25,00 € na categoria "Devoluções"

  Cenário: FAT-03 — um documento anulado não é usado
    Quando digitalizo uma fatura cujo QR tem "E:A"
    Então vejo o aviso "Documento anulado"
    E os campos são lidos do texto da fatura

  Cenário: FAT-04 — sem QR, a app lê o texto
    Dado uma fatura sem QR com as linhas "NIF: 501000003", "Data: 15-12-2026", "Total IVA 1,32" e "TOTAL 12,40 EUR"
    Quando a digitalizo
    Então o valor fica 12,40 €, a data 2026-12-15 e a entidade "Loja A"

  Cenário: FAT-05 — na dúvida, o campo fica vazio
    Dado uma fatura ilegível
    Quando a digitalizo
    Então o valor, a data e a entidade ficam vazios
    E o cursor fica no valor

  Cenário: FAT-06 — um NIF novo fica associado à entidade escolhida
    Dado uma fatura com o NIF 512000000, que nenhuma entidade tem
    Quando escolho a entidade "Loja B" e gravo
    Então a entidade "Loja B" passa a ter o NIF 512000000
    E a próxima fatura com esse NIF escolhe "Loja B" sem perguntar

  Cenário: FAT-07 — a fatura vai para o Drive e serve a garantia
    Dado que estou sem rede
    Quando gravo a despesa digitalizada com "Tem garantia"
    Então a despesa fica gravada com "Fatura pendente"
    E quando houver rede a fatura é enviada para "Finance/Receipts/2026/12/"
    E a garantia fica com a mesma fatura

  Cenário: FAT-08 — o nome impresso na fatura não cria outra entidade
    Quando digitalizo uma fatura com o NIF 501000003 e o nome "LOJA A - COMÉRCIO ALIMENTAR, S.A."
    Então a entidade é "Loja A"
    E não é criada nenhuma entidade nova

  Cenário: FAT-09 — anexar uma fatura a um movimento já gravado
    Dado um movimento de 12,40 € sem fatura
    Quando toco em "Anexar fatura" e escolho um PDF de 25,30 €
    Então o movimento continua com 12,40 €
    E a app avisa que a fatura é de 25,30 €
    E depois do envio vejo "Ver fatura"

  Cenário: FAT-10 — remover a fatura
    Dado que dois movimentos têm a mesma fatura
    Quando removo a fatura do primeiro e confirmo
    Então o movimento não muda e volta a mostrar "Anexar fatura"
    E o ficheiro continua no Drive
    Quando a removo também do segundo
    Então o ficheiro vai para o lixo do Drive

  Cenário: FAT-11 — anexar no Hub uma fatura recebida por e-mail
    Dado uma despesa de 12,40 € da "Loja A", de 2026-12-15, sem fatura
    Quando a abro no Hub, arrasto um PDF para o detalhe e carrego em "Enviar para o Google Drive"
    Então o PDF fica em "Finance/Receipts/2026/12/" com o nome "2026-12-15_Loja A_12,40.pdf"
    E o movimento e os saldos não mudam
    E a app também mostra "Ver fatura"

  Cenário: FAT-12 — o envio falha no Hub
    Dado que escolhi duas fotografias para uma despesa no Hub
    Quando o Google Drive não responde
    Então a despesa continua sem fatura e o Hub explica porquê
    E posso enviar outra vez sem voltar a escolher as fotografias
    E o Drive fica com um só ficheiro

  Cenário: FAT-13 — a fatura está por enviar num telemóvel
    Dado uma despesa com uma fatura por enviar no telemóvel
    Quando a abro no Hub
    Então vejo que há uma fatura por enviar e não posso anexar outra
    Quando a removo e confirmo
    Então posso anexar outra no Hub
    E o telemóvel já não envia a sua
```

## Funcionalidade: Movimentos recorrentes

```gherkin
# language: pt
Funcionalidade: Confirmar os movimentos que se repetem todos os meses
  Para não escrever a renda e as subscrições todos os meses
  Como dono
  Quero que apareçam por confirmar no dia certo e só contem depois disso

  Contexto:
    Dado a conta "Conta Ordem" com saldo de 2 000,00 €
    E o recorrente "Senhorio A" de 500,00 €, ao dia 5, pago com "MB Way" da "Conta Ordem"

  Cenário: REC-01 — dois meses sem abrir a app criam dois pendentes
    Dado que a última vez criada foi a de outubro de 2026
    Quando abro a app a 2026-12-23
    Então vejo pendentes de 2026-11-05 e 2026-12-05
    E o saldo da "Conta Ordem" continua 2 000,00 €
    E abrir a app outra vez não cria mais nenhum

  Cenário: REC-02 — confirmar com um toque
    Dado um pendente de "Senhorio A" de 2026-12-05
    Quando toco em "Confirmar" a 2026-12-23
    Então fica uma despesa de 500,00 € com data 2026-12-05
    E o saldo da "Conta Ordem" passa a 1 500,00 €
    E "Desfazer" volta a pôr o movimento nos pendentes

  Cenário: REC-03 — o valor varia
    Dado o recorrente "Energia A" com "O valor varia" e 45,00 € como último valor
    Quando toco em "Confirmar" e escrevo 52,30 €
    Então a despesa fica com 52,30 €
    E o mês seguinte sugere 52,30 €

  Cenário: REC-04 — saltar um mês
    Quando salto o pendente de dezembro
    Então nenhum saldo nem resumo muda
    E o mês fica no histórico do recorrente como "saltado"
    E posso voltar a pô-lo nos pendentes

  Cenário: REC-05 — o último mês
    Dado o recorrente "Prestação" ao dia 10, que termina em março de 2027
    Quando vejo o recorrente a 2027-01-02
    Então leio "faltam 3"
    E depois de criar o de março o recorrente para sozinho

  Cenário: REC-06 — parar e voltar a repetir
    Dado que parei "Senhorio A" em outubro de 2026
    Quando o volto a repetir a 2027-01-02
    Então a próxima vez é 2027-01-05
    E não são criados os meses em que esteve parado

  Cenário: REC-07 — outro aparelho cria o mesmo mês
    Dado que confirmei o pendente de dezembro neste telemóvel
    Quando um segundo aparelho, que ainda não o sabia, cria o de dezembro
    Então o servidor recusa essa gravação
    E o movimento continua confirmado

  Cenário: REC-08 — usa algo que foi arquivado
    Dado que arquivei o método "MB Way"
    Quando chega o dia 5
    Então não é criado nenhum pendente e o recorrente aparece "Por rever"
    E quando escolho outro método são criados os meses em falta

  Cenário: REC-09 — o Hub cria os meses em falta
    Dado que a última vez criada foi a de outubro de 2026
    E que não abro a app desde então
    Quando abro o Hub com rede a 2026-12-23
    Então vejo no Hub pendentes de 2026-11-05 e 2026-12-05
    E o saldo da "Conta Ordem" continua 2 000,00 €
    E abrir a app a seguir não cria mais nenhum

  Cenário: REC-10 — o telemóvel sem rede cria o mês que o Hub já confirmou
    Dado que o Hub criou e confirmou o movimento de dezembro
    E que o telemóvel, sem rede, também criou o de dezembro
    Quando o telemóvel volta a ter rede
    Então fica um só movimento de dezembro, confirmado
    E o saldo da "Conta Ordem" só desce uma vez
```

## Funcionalidade: Início

```gherkin
# language: pt
Funcionalidade: Ver o que precisa de mim e como corre o mês
  Para decidir sem percorrer listas
  Como dono
  Quero abrir a app e ver primeiro o que falta tratar e depois os números do mês

  Contexto:
    Dado que em novembro gastei 210,00 € até ao dia 10 e 260,00 € no mês inteiro

  Cenário: INI-01 — nada por tratar
    Dado que não há pendentes, extratos por pagar nem nada nos próximos 7 dias
    Quando abro a app
    Então o cartão "Atenção" aparece em primeiro lugar com "Nada pendente"

  Cenário: INI-02 — muitos pendentes não escondem o resto
    Dado que há 9 pendentes por confirmar
    Quando abro a app
    Então vejo 3 pendentes e "Ver todos (9)"

  Cenário: INI-03 — comparar com o mesmo dia do mês anterior
    Dado que gastei 300,00 € em dezembro
    Quando abro a app a 2026-12-10
    Então "Gastos" mostra 300,00 € e "mais 90,00 € do que a 10 de novembro"
    E a 2026-12-31 compara com os 260,00 € do mês inteiro

  Cenário: INI-04 — o mês anterior não tem os totais por dia
    Dado que novembro foi gravado sem os totais por dia
    Quando abro a app a 2026-12-10
    Então "Gastos" mostra 300,00 € sem comparação

  Cenário: INI-05 — personalizar o ecrã sem rede
    Dado que estou sem rede
    Quando ponho "Round Up" antes de "Saldos" e escondo "Este mês"
    Então o Início muda logo e mantém-se depois de reabrir a app
    E o cartão "Atenção" continua em primeiro lugar
    E as definições do Hub e da Tech não mudam quando a rede volta

  Cenário: INI-06 — esconder os valores
    Quando toco em "Esconder valores"
    Então todos os valores do Início passam a "•••"
    E continuam escondidos depois de reiniciar a app
    E os outros ecrãs continuam a mostrar os valores

  Cenário: INI-07 — cada número abre a sua lista
    Quando toco em "Gastos"
    Então abro os Movimentos de dezembro só com os gastos
    E "Voltar" devolve-me ao Início

  Cenário: INI-08 — vários extratos do mesmo cartão
    Dado que o "Cartão B" tem os extratos de outubro (59,98 €) e de novembro (40,00 €) por pagar
    Então a Atenção mostra uma só linha "2 extratos Cartão B" com 99,98 €
    E a data de pagamento do mais antigo
    Quando toco nessa linha
    Então abro o cartão, com os dois extratos

  Cenário: INI-09 — alterações feitas noutro aparelho
    Dado que a app está fechada
    E que noutro aparelho mudei o nome de uma conta e apaguei outra
    Quando abro a app com rede
    Então a conta aparece com o nome novo
    E a conta apagada já não aparece
```

## Funcionalidade: Painel e movimentos (Hub)

```gherkin
# language: pt
Funcionalidade: Perceber os números do painel
  Para confiar nos totais
  Como dono
  Quero abrir, a partir de cada número, os movimentos que o explicam

  Cenário: PNL-01 — abrir os movimentos a partir do painel
    Dado que em dezembro gastei 188,32 € em Supermercado
    Quando carrego em "Supermercado" no painel de dezembro
    Então vejo só esses movimentos, com o total de 188,32 €
    E o filtro fica no endereço, por isso "Voltar" devolve-me ao painel

  Cenário: PNL-02 — confirmar um pendente de valor variável no Hub
    Dado que há um pendente "Luz" de 45,00 € cujo valor varia
    Quando o abro no Hub e carrego em "Confirmar…"
    Então o valor vem selecionado, pronto a mudar
    E só conta nos saldos depois de confirmar

  Cenário: PNL-03 — registar uma despesa só com o teclado
    Dado que o método pré-definido é "MB Way"
    Quando carrego em "N", escrevo "12,34", passo ao comerciante, escrevo "Loja A" e carrego em Enter
    Então o movimento fica gravado com a categoria que a regra de "Loja A" dá
    E tenho 10 segundos para "Desfazer"

  Cenário: PNL-04 — o mesmo movimento alterado em dois aparelhos
    Dado uma despesa de 40,00 € e um telemóvel sem rede
    E que no telemóvel mudei o valor para 45,00 €
    Quando no Hub mudo o valor para 50,00 € e o telemóvel volta a ter rede
    Então a despesa fica com 50,00 € e o saldo conta-a uma só vez
    E o telemóvel avisa que a alteração não foi guardada, mesmo que a app tenha sido fechada

  Cenário: PNL-05 — o Hub não grava sem rede
    Dado que o Hub ficou sem ligação
    Quando abro um movimento
    Então vejo os dados, mas "Editar" e "Eliminar" estão desligados, com a razão ao lado

  Cenário: PNL-06 — mudar a categoria de vários movimentos
    Dado que filtrei novembro por "Compras & Roupa" e há 32 movimentos
    Quando seleciono todos, escolho "Jogos & Lazer" e confirmo
    Então os 32 mudam de categoria e os totais de novembro acompanham
    Quando carrego em "Desfazer"
    Então cada um volta à categoria e à origem que tinha

  Cenário: PNL-07 — pôr vários movimentos por conta de uma pessoa
    Dado três despesas de 10,00 €, 20,00 € e 30,00 €, a última já com 50% por conta de "Familiar A"
    Quando as seleciono e escolho "Familiar A" com 50/50
    Então o resumo diz que mudam 2, que 1 já está assim, e que o saldo de "Familiar A" sobe 15,00 €

  Cenário: PNL-08 — um dos selecionados mudou noutro aparelho
    Dado que selecionei 5 movimentos
    E que noutro aparelho mudei o valor de um deles
    Quando mudo a categoria dos 5
    Então 4 mudam, o outro fica como estava, e o resultado diz isso

  Cenário: PNL-09 — exportar a lista para o Excel
    Dado que filtrei novembro por "Gastos" e o total é 1 196,74 €
    Quando exporto para CSV e abro o ficheiro no Excel em português
    Então cada movimento tem as suas colunas, com datas e valores reconhecidos
    E a soma de "A minha parte" é -1 196,74 €
```

## Funcionalidade: Contas e configuração inicial (Hub)

```gherkin
# language: pt
Funcionalidade: Configurar as contas no Hub
  Para não depender do telemóvel
  Como dono
  Quero criar e corrigir contas, cartões, métodos e categorias no browser

  Cenário: CFG-01 — interromper e retomar a configuração inicial
    Dado que ainda não há contas
    Quando crio "Banco A" com 1 234,56 €, avanço até às categorias e fecho a página
    Então "Hoje" convida-me a acabar a configuração inicial
    E ao voltar, neste browser, continuo no passo das categorias, com a conta já gravada

  Cenário: CFG-02 — corrigir o saldo de abertura
    Dado uma conta com saldo de abertura de 1 000,00 € e saldo atual de 4 287,82 €
    Quando corrijo o saldo de abertura para 1 100,00 €
    Então o saldo atual passa a 4 387,82 €

  Cenário: CFG-03 — corrigir a dívida na abertura de um cartão
    Dado "Cartão C" com 50,00 € de dívida na abertura, no extrato de novembro de 2025
    Quando corrijo a dívida para 80,00 €
    Então a dívida do cartão e o extrato de novembro de 2025 sobem 30,00 €

  Cenário: CFG-04 — uma conta em uso não se apaga
    Dado que "Banco A" tem movimentos
    Quando a tento apagar
    Então vejo que só pode ser arquivada, e nada muda

  Cenário: CFG-05 — a mesma conta alterada em dois aparelhos
    Dado que abri a mesma conta para editar em dois browsers
    Quando mudo o nome num e o saldo de abertura no outro
    Então a conta fica com as duas alterações
```

## Funcionalidade: Ficha do comerciante (Hub)

```gherkin
# language: pt
Funcionalidade: Corrigir a ficha do comerciante no Hub
  Para manter um só nome por empresa
  Como dono
  Quero editar o nome, os NIF e as restantes informações de cada entidade

  Contexto:
    Dado a entidade "Loja A" com o NIF 501000003 e 12 movimentos
    E a entidade "LOJA A SA" sem NIF e com 3 movimentos

  Cenário: ENT-01 — um NIF inválido é recusado
    Quando adiciono o NIF 501000004 à ficha de "LOJA A SA"
    Então vejo o erro "NIF inválido"

  Cenário: ENT-02 — um NIF de outra entidade não é duplicado
    Quando adiciono o NIF 501000003 à ficha de "LOJA A SA"
    Então vejo "Pertence a «Loja A». Mover para esta entidade ou fundir as duas?"

  Cenário: ENT-03 — renomear atualiza todos os movimentos
    Quando mudo o nome de "LOJA A SA" para "Loja A Centro"
    Então os 3 movimentos mostram "Loja A Centro" na app e no Hub

  Cenário: ENT-04 — fundir junta tudo na entidade que fica
    Quando fundo "LOJA A SA" em "Loja A"
    Então "Loja A" fica com 15 movimentos e o NIF 501000003
    E "LOJA A SA" deixa de aparecer na lista
    E os totais por categoria do mês não mudam

  Cenário: ENT-05 — uma fusão interrompida acaba sozinha
    Dado que fechei a página a meio de fundir "LOJA A SA" em "Loja A"
    Quando volto a abrir "Entidades"
    Então a fusão continua até ao fim
    E "Loja A" fica com 15 movimentos, sem usos contados duas vezes

  Cenário: ENT-06 — um movimento gravado sem rede na entidade que saiu
    Dado que fundi "LOJA A SA" em "Loja A"
    E que um telemóvel sem rede gravou uma despesa em "LOJA A SA" antes de o saber
    Quando o telemóvel sincroniza e abro "Entidades" no Hub
    Então a despesa passa para "Loja A"
```

## Funcionalidade: Dinheiro das reparações (ponte com o castro's tech)

```gherkin
# language: pt
Funcionalidade: Confirmar na Finance o dinheiro que passou pelas minhas contas
  Para que os saldos fiquem certos sem misturar o hobby com as minhas finanças
  Como dono
  Quero confirmar cada pagamento das reparações com um toque

  Contexto:
    Dado as contas "Carteira", "Conta Ordem" e "Cartão B" (fecho a 15, pagamento a 16)
    E que a Tech registou "WO-0042 · pagamento" de +70,00 € em 26/12/2026, com a origem "Numerário"

  Cenário: PON-01 — a primeira vez pergunta a conta e guarda a escolha
    Dado que a origem "Numerário" ainda não tem conta
    Quando toco em "Confirmar…", escolho "Carteira" e deixo "Usar sempre esta conta" ligado
    Então o saldo da "Carteira" sobe 70,00 €
    E a Tech mostra "Finance: confirmado"
    E o próximo pagamento em numerário confirma-se com um toque

  Cenário: PON-02 — não conta como rendimento
    Quando confirmo o pagamento
    Então os rendimentos, os gastos e a taxa de poupança do mês não mudam
    E o movimento aparece na categoria neutra "castro's tech"

  Cenário: PON-03 — uma peça paga com o cartão segue o extrato
    Dado o evento "WO-0043 · peça" de -12,00 € em 20/12/2026
    Quando o confirmo no "Cartão B"
    Então entra no extrato de janeiro de 2027 e no mês 2027-01

  Cenário: PON-04 — corrigir na Tech depois de confirmado
    Dado que confirmei os 70,00 € na "Carteira"
    Quando corrijo o pagamento na Tech para 65,00 €
    Então tenho por confirmar um estorno de -70,00 € e um pagamento de +65,00 €
    E, confirmados os dois, a "Carteira" fica só com mais 65,00 €

  Cenário: PON-05 — o estorno segue o dinheiro
    Dado que confirmei os 70,00 € na "Carteira" e depois mudei o movimento para a "Conta Ordem"
    Quando o pagamento é anulado na Tech
    Então o estorno sai da "Conta Ordem", sem me perguntar a conta

  Cenário: PON-06 — o original foi ignorado
    Dado que ignorei o pagamento e a Tech criou um estorno
    Então o estorno avisa que o original foi ignorado e sugere ignorá-lo também

  Cenário: PON-07 — o valor mudou entretanto
    Dado que vejo +70,00 € na lista
    E que a Tech muda o valor para 65,00 € antes de eu tocar em "Confirmar"
    Quando toco em "Confirmar"
    Então nada é gravado
    E vejo "Este movimento mudou entretanto e nada foi gravado" e o valor novo

  Cenário: PON-08 — confirmado em dois aparelhos
    Quando confirmo o mesmo evento em dois telemóveis
    Então existe um só movimento e o saldo sobe 70,00 € uma só vez

  Cenário: PON-09 — sem rede
    Dado que o telemóvel está sem rede
    Então vejo os movimentos por confirmar com os botões desligados
    E a explicação de que se confirmam só com rede

  Cenário: PON-10 — anterior à abertura da conta
    Dado um evento com data anterior à abertura da "Carteira"
    Quando tento confirmá-lo nessa conta
    Então a app recusa, porque o saldo de abertura já inclui esse dinheiro
    E posso ignorá-lo ou escolher outra conta

  Cenário: PON-11 — confirmado na conta errada
    Dado que confirmei os 70,00 € na "Carteira"
    Quando abro o movimento e uso "Mudar conta" para a "Conta Ordem"
    Então a "Carteira" desce 70,00 € e a "Conta Ordem" sobe 70,00 €
    E o valor e a data continuam bloqueados

  Cenário: PON-12 — a conta de uma origem foi arquivada
    Dado que a origem "Numerário" aponta para uma conta arquivada
    Quando quero confirmar o pagamento
    Então a app volta a perguntar a conta
```
