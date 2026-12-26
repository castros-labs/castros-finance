# Requisitos — castros-finance (`US-FIN` / `RF-FIN`)

> Âmbito: a app Android **castros-finance** e o **módulo Finance do Castro's Hub**. Um requisito sem indicação aplica-se aos dois. Os RNF globais (`RNF-01…32`) e os requisitos transversais (`RF-HUB`) estão no [castros-hub](https://github.com/castros-labs/castros-hub/tree/main/docs/01-requirements).
>
> **Prioridade:** `M` Must · `S` Should · `C` Could. **Release:** ver o [roadmap](https://github.com/castros-labs/castros-hub/blob/main/docs/07-roadmap.md). As regras de negócio detalhadas estão em [04-domain](04-domain/).

## Resumo por épico

| Épico | US | RF | Release |
|---|---|---|---|
| E1 — Configuração inicial e contas | US-FIN-01…03 | RF-FIN-01…08 | R1 (posições: R4) |
| E2 — Registo de movimentos | US-FIN-04…08, 31…32 | RF-FIN-09…20, 77…88 | R1 |
| E3 — Categorização automática | US-FIN-09…11 | RF-FIN-21…27 | R1 |
| E4 — Cartões de crédito | US-FIN-12…14 | RF-FIN-28…34 | R1 |
| E5 — Round Up | US-FIN-15 | RF-FIN-35…37 | R1 |
| E6 — Resumos, dashboards e património | US-FIN-16…18 | RF-FIN-38…44, 76, 89 | R1 (património: R4) |
| E7 — Investimentos | US-FIN-19…21 | RF-FIN-45…51 | R4 |
| E8 — Certificados de Aforro e PPR | US-FIN-22…23 | RF-FIN-52…57 | R4 |
| E9 — Desafio e Calculadora de Alocação | US-FIN-24…25 | RF-FIN-58…62 | R4 |
| E10 — Garantias | US-FIN-26 | RF-FIN-63…66 | R4 |
| E11 — Veículos e alertas | US-FIN-27…28 | RF-FIN-67…71 | R4 |
| E12 — Ponte com o castro's tech (consumidor) | US-FIN-29 | RF-FIN-72…73 | R2 |
| E13 — Segurança da app | US-FIN-30 | RF-FIN-74…75 | R0/R1 |

---

## E1 — Configuração inicial e contas

### US-FIN-01 — Configurar as minhas contas com saldos de abertura · `M` · R1

**Como** dono, **quero** criar as minhas contas com o saldo atual **para** começar do zero sem migrar o histórico do Excel.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-01** | **Assistente de configuração inicial** (app e Hub), por passos: contas → cartões → métodos de pagamento → categorias → buffers → (R4) posições, CA, PPR, Desafio, veículos e garantias ativas. Cada passo pode ser saltado e retomado mais tarde. | • Cada passo grava logo, e o que foi feito num lado aparece no outro. `finance/main.onboardingCompletedAt` só é gravado ao concluir; até lá, o ecrã inicial da app e o "Hoje" do Hub convidam a acabar.<br>• O passo onde se ficou é lembrado só naquele telemóvel ou browser.<br>• A app e o Hub funcionam com o assistente incompleto. |
| **RF-FIN-02** | **Tipos de conta**: `cash` (Numerário), `checking` (Conta à ordem / Multibanco / Banco A), `broker` (corretoras: saldo em dinheiro), `emergencyFund`, `savingsCertificates`, `ppr`, `creditCard`. Campos: nome, instituição, cor, ordem, `includeInNetWorth`. | • O tipo não muda depois de criada a conta.<br>• No Hub, a ordem muda-se com botões subir e descer.<br>• Os tipos determinam o grupo no património (ver [net worth](04-domain/net-worth-and-dashboards.md)). |
| **RF-FIN-03** | **Saldo e data de abertura** por conta. Não é possível registar movimentos com data anterior à data de abertura da conta. | • O saldo inicial é igual a `openingBalanceCents`. Corrigi-lo depois move o saldo atual só pela diferença; num cartão, move também o extrato da data de abertura.<br>• Tentar uma data anterior mostra "Data anterior à abertura da conta".<br>• A data de abertura não pode passar para depois do primeiro movimento da conta. Esta verificação precisa de ligação à internet. |
| **RF-FIN-04** | Uma conta com movimentos **não pode ser apagada**, apenas **arquivada** (fica oculta nas listas de escolha e mantém o histórico). | • Só se apaga uma conta sem movimentos (mesmo eliminados), sem métodos de pagamento e que não pague nenhum cartão. Precisa de ligação à internet e fica no registo de alterações.<br>• Arquivar uma conta com saldo diferente de zero pede confirmação. |

### US-FIN-02 — Configurar os meus métodos de pagamento · `M` · R1

**Como** dono, **quero** definir os métodos de pagamento e a conta que cada um debita **para** que o registo rápido e o Round Up funcionem sem pensar.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-05** | Métodos de pagamento com `kind` (`cash`, `debitCard`, `creditCard`, `mbway`, `transfer`, `directDebit`), conta associada e configuração de **Round Up** (ativo, passo, multiplicador, carteira de destino). Um método é o **pré-definido** no registo rápido. | • Os métodos de cartão de crédito só podem estar associados a contas `creditCard`.<br>• O Round Up só pode ser ativado em métodos de contas `broker` ou `checking`.<br>• Um método com movimentos só pode ser arquivado. Arquivar ou apagar o pré-definido deixa o registo rápido sem método escolhido. |

### US-FIN-03 — Registar posições e compromissos que já tenho · `M` · R1/R4

**Como** dono, **quero** introduzir as posições atuais (ETFs, CA, PPR), as categorias e as preferências **para** ver o património correto desde o primeiro dia.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-06** | (R4) **Posições de abertura**: trades com `source: opening` (quantidade e preço médio à data), lotes de CA com saldo atual, planos PPR com capital investido e valor atual. **Não geram movimentos de dinheiro.** | • As posições de abertura não alteram saldos de contas nem resumos mensais. |
| **RF-FIN-07** | **Categorias**: as 23 categorias iniciais ([seed](07-seed-data.md)) são criadas na configuração e podem ser renomeadas, reordenadas e arquivadas, e podem ser criadas novas. As categorias de sistema (neutras) não podem ser apagadas nem mudar de tipo. | • Arquivar uma categoria em uso mantém-na nas transações existentes.<br>• O grupo decide o tipo e não muda depois de criada a categoria, porque os resumos já foram contados com ele.<br>• Criar as iniciais outra vez, ou em dois aparelhos ao mesmo tempo, só acrescenta as que faltam. |
| **RF-FIN-08** | **Definições**: buffers por conta (Calculadora), dias de alerta (garantias 30; veículos 30/15/7; contagem regressiva 90), dia do lembrete do cartão (16), dia do lembrete do PPR (28), objetivos anuais de património. | • Valores pré-definidos conforme o [seed](07-seed-data.md#default-settings). |

## E2 — Registo de movimentos

### US-FIN-04 — Registar uma despesa em segundos · `M` · R1

**Como** dono, **quero** registar uma despesa em ≤ 3 toques **para** deixar de adiar o registo como fazia no Excel.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-09** | **Registo rápido** (botão flutuante na app; atalho `N` no Hub): teclado numérico com foco imediato → entidade (recentes + pesquisa) → **Guardar**. A categoria é sugerida automaticamente, o método é o pré-definido e a data é hoje. Os restantes campos (descrição, data, método, terceiro, garantia, notas) ficam num painel "Mais detalhes". No Hub escreve-se tudo com o teclado e guarda-se com Enter. | • Com uma entidade recente: valor + 1 toque na entidade + "Guardar" = **≤ 3 toques, < 10 s** (RNF-03).<br>• A categoria aparece antes de guardar e pode ser trocada com 1 toque. |
| **RF-FIN-10** | Cada gravação é **um batch atómico** que funciona offline: transação + saldos + resumo mensal + extrato do cartão + estatísticas da entidade + saldo do terceiro + Round Up, tudo com `increment()`. Se outro aparelho mudou entretanto o mesmo movimento, a alteração é **recusada inteira** e o dono é avisado. O **Hub só grava com rede**. Ver o [Ledger Writer](05-architecture.md#ledger-writer). | • Sem rede, o movimento aparece de imediato na lista e nos saldos.<br>• Depois de sincronizar, os saldos são iguais em todos os dispositivos.<br>• O mesmo movimento alterado em dois aparelhos conta uma só vez, e o aviso aparece mesmo que a app tenha sido fechada antes de sincronizar.<br>• Sem rede, o Hub mostra tudo, mas os botões de gravar ficam desligados. |
| **RF-FIN-11** | **Entidades**: criadas automaticamente ao escrever um nome novo. Deduplicação por `normalizedName` (minúsculas, sem acentos, espaços normalizados). Possibilidade de fundir duas entidades. | • "Café Central" e "cafe  central" correspondem à mesma entidade.<br>• Fundir move as transações e soma as estatísticas de categoria. |

### US-FIN-05 — Registar receitas, transferências, investimentos e levantamentos · `M` · R1

**Como** dono, **quero** registar todos os tipos de movimento **para** que os saldos de todas as contas batam certo.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-12** | Tipos: `income`, `expense`, `transfer`, `investment`, `settlement`. Campos obrigatórios por tipo conforme a [matriz de efeitos](04-domain/transactions-and-third-parties.md#effects-matrix). | • O formulário só mostra os campos aplicáveis ao tipo. |
| **RF-FIN-13** | **Transferência** de A para B (contas diferentes). Um **levantamento** é uma transferência de uma conta para o Numerário (atalho "Levantamento"). Um **pagamento ou adiantamento do cartão** é uma transferência para uma conta `creditCard` (atalho "Pagar cartão"). | • Uma transferência nunca entra em Rendimentos vs. Gastos.<br>• Um levantamento nunca gera Round Up. |
| **RF-FIN-14** | Os efeitos de cada tipo em saldos e resumos seguem a [matriz de efeitos](04-domain/transactions-and-third-parties.md#effects-matrix) (as categorias de atividade, como Segunda Mão, ficam separadas). | • Testes unitários cobrem todas as linhas da matriz. |

### US-FIN-06 — Acertos com terceiros · `M` · R1

**Como** dono, **quero** marcar despesas pagas por mim em nome de outras pessoas (ex.: Familiar A) e registar os reembolsos **para** saber quanto me devem sem que isso conte como gasto meu.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-15** | Numa despesa ou receita, um campo opcional **"Por conta de"** (terceiro) com **partilha**: 100% (por defeito), 50/50, outra percentagem (1–100) ou um **valor em euros**. A parte do terceiro (`shareCents`) é **neutra**: não conta como gasto meu e aumenta o saldo do terceiro. Se o valor do movimento mudar, a percentagem recalcula a parte e o valor em euros mantém-se. | • Uma despesa de 40,00 € 100% Familiar A: gastos do mês +0 €, Familiar A deve +40,00 €.<br>• Uma despesa de 40,00 € 50/50: gastos +20,00 €, Familiar A deve +20,00 €.<br>• 13,50 € em 40,00 €: gastos +26,50 €, Familiar A deve +13,50 €.<br>• Uma parte maior do que o movimento é recusada. |
| **RF-FIN-16** | **Acerto** (`settlement`) com direção `in` (o terceiro paga-me ou adianta) ou `out` (eu pago-lhe). Movimenta a conta e o saldo do terceiro; é neutro nos relatórios. Vem preenchido com o que falta acertar, pode passar desse valor e nunca usa um cartão de crédito. Regista-se na app e no Hub. | • Um adiantamento do Familiar A de 300,00 € (`in`) deixa o saldo do Familiar A em −300,00 € (crédito a favor dele). |
| **RF-FIN-17** | Lista de **terceiros** com saldo (positivo = devem-me; negativo = devo eu) e histórico das transações associadas. Cada terceiro pode ter um **saldo inicial**. Só se arquiva com o saldo a zero e só se apaga sem movimentos. Tudo na app e no Hub. | • O saldo é igual ao saldo inicial mais a soma das partes e dos acertos (verificado por um teste de reconstrução).<br>• Dois terceiros não podem ter o mesmo nome, mesmo com outros acentos ou maiúsculas. |

### US-FIN-07 — Movimentos recorrentes como pendentes · `M` · R1

**Como** dono, **quero** que o salário e as subscrições apareçam como pendentes no dia certo **para** os confirmar com 1 toque, ajustando o valor se for preciso.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-18** | **Modelos recorrentes** (mensais, dia 1–28) de despesas, receitas e transferências, com valor fixo ou **"O valor varia"** e último mês opcional (**"Termina em"**). Ao abrir a app ou o Hub (este só com rede) e à meia-noite, são criadas transações `pending` para cada mês em falta até hoje. Uma transação pendente **não afeta** saldos nem resumos até ser confirmada. Ações: confirmar (com edição do valor e da data), saltar este mês, parar, voltar a repetir e apagar o modelo. Um movimento já gravado pode passar a repetir-se ("Repetir todos os meses"). | • Abrir a app ao fim de 2 meses sem a abrir cria 2 pendentes, não mais.<br>• A app e o Hub podem criar o mesmo mês: fica um só movimento e, se já estava confirmado, continua confirmado.<br>• A geração é idempotente: ID determinístico `rec-{templateId}-{YYYY-MM}`, também no recibo de gravação, que o servidor só aceita uma vez.<br>• Os meses em atraso de um modelo são criados numa só gravação, com a próxima data já certa.<br>• Um recorrente novo nunca cria meses para trás.<br>• Com "O valor varia", Confirmar abre primeiro o movimento; o valor confirmado é a sugestão do mês seguinte.<br>• Depois do último mês, o modelo para sozinho. |

### US-FIN-08 — Editar e eliminar sem estragar os saldos · `M` · R1

**Como** dono, **quero** corrigir ou apagar um movimento **para** manter os saldos e os relatórios corretos.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-19** | **Editar** = um batch que reverte os efeitos antigos e aplica os novos (incluindo a mudança de mês de imputação, de conta ou de extrato). | • Mudar a data de 15 para 16 numa compra com cartão move o valor do extrato de janeiro para o de fevereiro. |
| **RF-FIN-20** | **Eliminar** = soft delete (`deletedAt`) com reversão dos efeitos, entrada em `audit/` e opção "Desfazer" durante 10 s. Movimentos vindos da ponte não se eliminam nem editam aqui (só se anulam através de um estorno da Tech), exceto a **conta**, que se pode mudar (RF-FIN-73). | • Depois de eliminar, os saldos e os resumos voltam exatamente aos valores anteriores. |
| **RF-FIN-88** | **Alterar vários de uma vez** (Hub): "Selecionar" em qualquer lista de movimentos, um a um ou todos os que o filtro mostra. Só **despesas e receitas confirmadas**. Muda-se a **categoria** (só as que servem para todos os tipos selecionados) ou o **"Por conta de"** (uma pessoa com a mesma percentagem para todos, ou ninguém). Antes, um resumo diz quantos mudam, quantos já estão assim e quanto muda no saldo de cada pessoa. São alterados **um a um**, com progresso e "Parar", e "Desfazer" repõe o que cada um tinha enquanto o resultado estiver aberto. Só com rede. | • Os saldos, os resumos e os contadores ficam iguais aos de alterar cada um no formulário.<br>• Um movimento alterado ou eliminado entretanto noutro aparelho fica como está, e o resultado diz quantos foram.<br>• Parar, perder a ligação ou sair da página a meio nunca deixa um movimento meio alterado nem conta a dobrar; "Continuar" faz só os que faltam.<br>• A categoria fica como escolhida à mão, e nenhuma regra é criada. |

### US-FIN-31 — Digitalizar a fatura e deixar a app preencher a despesa · `M` · R1

**Como** dono, **quero** digitalizar a fatura ao registar uma despesa e que a app preencha o valor, a data e a entidade **para** registar mais depressa e ter a fatura guardada no Drive.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-77** | **Digitalizar fatura**: no registo rápido, um botão com ícone de câmara ao lado do valor abre o **digitalizador de documentos do telemóvel** (deteção das margens, recorte, correção de perspetiva, até 5 páginas). Alternativas: **"Escolher ficheiro"** (PDF ou imagem, ex.: fatura recebida por email) e, numa transação já gravada ou pendente, **"Anexar fatura"**, que não muda nenhum campo. No Hub: **"Anexar fatura"** no detalhe de um movimento já gravado ou pendente, por arrastar e largar ou a escolher (um PDF até 5 MB, ou até 5 fotografias), sem digitalização nem leitura. | • Funciona sem rede. O digitalizador da Google é descarregado na primeira utilização, que precisa de rede; sem ele, a app explica e propõe "Escolher ficheiro".<br>• Cancelar volta ao registo rápido sem alterar nada.<br>• Cada página fica com ≤ 800 KB (RF-HUB-15). |
| **RF-FIN-78** | **Leitura do código QR fiscal da AT** (Portaria 195/2020), com prioridade sobre o texto: `O` (total com impostos) → valor, `F` (AAAAMMDD) → data, `A` (NIF do emitente) → entidade, `D` (tipo) e `H` (ATCUD) ficam com a fatura. `FT`, `FS`, `FR` e `ND` → despesa; `NC` (nota de crédito) → **receita** na categoria Devoluções. Documento anulado (`E` = `A`), tipo não suportado, data futura ou QR incompleto → aviso e leitura do texto. | • Passa 100% dos casos `qr` de `finance-receipt.json`.<br>• Uma fatura com mais de 400 dias é lida, com aviso "Fatura antiga". |
| **RF-FIN-79** | **Leitura do texto** quando não há QR ou o QR falha: reconhecimento de texto **no telemóvel**. Total = maior valor numa linha com "TOTAL" ou "A PAGAR" que não seja IVA, subtotal, base ou desconto. Data = primeira data válida, não futura e com ≤ 400 dias. NIF do emitente = primeiro NIF válido numa linha com "NIF", "Contribuinte" ou "NIPC" que não seja do cliente/adquirente nem 999999990. **Na dúvida, o campo fica vazio: a app nunca adivinha.** | • Passa 100% dos casos `text` e `nif` de `finance-receipt.json`.<br>• Um campo não encontrado fica vazio e recebe o foco. |
| **RF-FIN-80** | **Entidade identificada pelo NIF**: o NIF do emitente é **sempre recolhido** (do QR ou do texto) e é a identidade da entidade (`nifs`). NIF conhecido → a entidade é escolhida sem perguntar e aparece com o **nome da ficha**, nunca com o nome impresso na fatura. NIF desconhecido → procura pelo nome lido; sem correspondência, propõe uma entidade nova com esse nome, guardado também como designação legal. Ao gravar, o NIF fica associado à entidade escolhida. Uma marca com várias lojas pode ter vários NIF, mas **um NIF pertence a uma só entidade**. A categoria segue a categorização habitual (RF-FIN-21…27). | • Uma fatura com o NIF da «Loja A» e o nome «LOJA A - COMÉRCIO ALIMENTAR, S.A.» fica na entidade «Loja A».<br>• A segunda fatura do mesmo NIF escolhe a entidade sozinha.<br>• Fundir entidades (RF-FIN-87) junta os NIF. |
| **RF-FIN-81** | **O dono confirma sempre**: os campos lidos aparecem marcados "da fatura" e são editáveis; **nada é gravado sem tocar em Guardar**. Se o dono já tinha escrito um valor diferente do lido, a app pergunta qual usar. | • Fatura com QR e entidade conhecida: Digitalizar → Guardar (2 toques mais a digitalização).<br>• Nada é gravado automaticamente. |
| **RF-FIN-82** | **Guardar no Drive**: as páginas juntam-se num PDF que entra na fila de uploads (RF-HUB-11…17) para `castro's labs/Finance/Receipts/{ano}/{mês}/`, com o nome `{data}_{entidade}_{valor}.pdf`. A transação guarda a referência `receipt` e mostra **"Fatura pendente"** até ao envio e depois **"Ver fatura"**. O que falhar, ou a autorização em falta, aparece na Atenção. Com **"Tem garantia"** (RF-FIN-66), a garantia usa a **mesma fatura**, sem segundo envio. | • Gravar a despesa não espera pelo upload (funciona offline).<br>• O envio segue com a app fechada.<br>• Uma fatura que falhou pode ser repetida ou descartada.<br>• A garantia criada a partir da despesa fica com o mesmo `fileId`.<br>• No Hub não há fila: a fatura é enviada na hora, só com rede. Se falhar, o movimento fica igual e pode repetir-se o envio sem voltar a escolher o ficheiro. |
| **RF-FIN-83** | **Privacidade**: a imagem e o texto são processados **só no telemóvel**, sem serviços externos nem IA na cloud. O texto lido **nunca** é guardado nem registado em logs ou no Crashlytics; só o ficheiro vai para o Drive do dono. O ML Kit envia à Google estatísticas de desempenho e utilização, nunca a fatura nem o que foi lido. As imagens temporárias são apagadas no fim da leitura. Eliminar a transação não apaga a fatura; **"Remover fatura"** põe-na no lixo do Drive, onde a Google a apaga ao fim de 30 dias. A app não entra nas cópias de segurança do Android. | • Com a rede desligada, a leitura funciona igual.<br>• O lint do RF-FIN-75 também proíbe registar o texto lido.<br>• "Remover fatura" existe na app e no Hub. No Hub também desiste de uma fatura que ainda está por enviar num telemóvel. |

### US-FIN-32 — Corrigir a ficha do comerciante no Hub · `M` · R1

**Como** dono, **quero** ver e corrigir a ficha de cada comerciante no Hub **para** manter um só nome por empresa, com o NIF certo.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-84** | **Página "Entidades"** no Hub: lista com pesquisa por nome ou NIF, NIF(s), número de usos (movimentos confirmados com categoria, do contador da entidade) e última utilização. O número exato de movimentos e o total gasto nos últimos 12 meses (só a parte do dono) estão na ficha, porque a lista não lê movimentos. Filtros **"Sem NIF"** e **"Nome parecido"** (nomes normalizados iguais ou um contido no outro, por palavras inteiras). | • Pesquisar "501000003" encontra a entidade com esse NIF.<br>• Abrir uma linha mostra a ficha.<br>• "Bar A" não é parecido com "Barbearia A". |
| **RF-FIN-85** | **Ficha do comerciante**, editável: nome (o que aparece nas listas), designação legal, NIF(s), método de pagamento pré-definido e notas. Mostra também as regras de categorização da entidade (com ligação às Regras) e os últimos movimentos. Um NIF novo é validado pelo **dígito de controlo**. Um NIF que já pertence a outra entidade não é duplicado: a ficha propõe **mover o NIF** ou **fundir as duas entidades**. | • Um NIF com dígito de controlo errado é recusado.<br>• "Pertence a «Loja B». Mover para esta entidade ou fundir as duas?" |
| **RF-FIN-86** | **Renomear** atualiza o `normalizedName` e o nome desnormalizado (`entityName`) em todos os movimentos da entidade, em lotes de ≤ 500 escritas, com progresso, e nos recorrentes. A descrição muda também quando é igual ao nome antigo (é o que a app grava quando fica vazia). Se ficar a meio, ou se um telemóvel sem rede gravar com o nome antigo, a ficha avisa e tem "Atualizar". Se o novo nome já existir noutra entidade, propõe fundir. | • Depois de renomear, as listas, a pesquisa e os dashboards mostram o novo nome, na app e no Hub. |
| **RF-FIN-87** | **Fundir** (detalha o RF-FIN-11): escolhe-se a entidade que fica. Os movimentos passam para ela (`entityId` e `entityName`), as `categoryStats` somam-se, os NIF juntam-se, as regras de categorização e os recorrentes da entidade que sai passam para a que fica e a que sai é eliminada (soft delete), com a indicação de para onde foi. Antes, um resumo mostra o que passa e avisa que não se pode desfazer. Uma fusão interrompida continua ao voltar a abrir Entidades. Fica uma entrada em `audit/`. | • Depois de fundir, nenhum movimento aponta para a entidade eliminada.<br>• Um movimento que um telemóvel sem rede gravou na entidade eliminada passa para a que ficou.<br>• Os totais por categoria do mês não mudam. |

## E3 — Categorização automática

### US-FIN-09 — Categoria automática ao registar · `M` · R1

**Como** dono, **quero** que a categoria seja escolhida sozinha **para** registar depressa e com consistência.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-21** | Motor de categorização com a **precedência** definida em [categorization.md](04-domain/categorization.md): (1a) entidade + palavra-chave; (1b) palavra-chave global; (2) entidade + tipo; (3) histórico (sugestão destacada); (4) "Por categorizar". Corre no dispositivo, offline. | • Passa 100% dos casos de `finance-categorization.json`. |
| **RF-FIN-22** | **Normalização do texto**: a comparação ignora maiúsculas e acentos (NFD sem diacríticos, minúsculas, espaços normalizados). A palavra-chave funciona como **prefixo** e tem de começar no início de uma palavra (a pontuação e o hífen contam como separadores). | • "GASOLÍNA" corresponde a "gasolina".<br>• `gasol` e `gasoleo` correspondem a "Gasóleo"; `gasóleo` corresponde a "gasoleo".<br>• "Megasolina" não corresponde.<br>• A app avisa quando uma palavra-chave tem menos de 3 letras.<br>• Passa 100% de `keywordMatch` em `finance-categorization.json`. |
| **RF-FIN-23** | Os tipos neutros recebem automaticamente a categoria de sistema: transferência para cartão → "Pagamento de Cartão"; outras transferências → "Transferência"; `investment` → "Investimento"; `settlement` → "Acerto Terceiros". | • Estes movimentos nunca ficam "Por categorizar". |

### US-FIN-10 — A app aprende com as minhas correções · `M` · R1

**Como** dono, **quero** que uma correção vire regra **para** não ter de corrigir a mesma coisa duas vezes.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-24** | Ao mudar a categoria de um movimento com entidade, ou ao escolhê-la à mão num movimento novo (já depois de gravado), a app e o Hub perguntam: **"Sempre para {entidade}"** (regra entidade + tipo), **"Quando a descrição tiver '{palavra}'"** (regra entidade + palavra-chave, com uma palavra sugerida) ou **"Só desta vez"**. | • Escolher uma regra cria-a com `source: learned`, ou atualiza a que já existe para o mesmo caso.<br>• Fechar a pergunta equivale a "Só desta vez".<br>• A palavra sugerida é a primeira palavra da descrição com ≥ 3 letras que não faz parte do nome da entidade. |
| **RF-FIN-25** | `entities/{id}.categoryStats` é atualizado com `increment` em cada gravação, edição (−1 na categoria antiga, +1 na nova) e eliminação. | • A reconstrução a partir das transações dá os mesmos valores. |

### US-FIN-11 — Gerir e testar regras · `S` · R1

**Como** dono, **quero** ver, ordenar, ativar e testar as regras **para** perceber porque é que um movimento caiu numa categoria.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-26** | **Hub — Regras**: lista por nível, na ordem em que contam (entidade, palavra-chave, tipo de movimento, categoria, aprendida, acertos, último uso), pesquisa, filtro por categoria e "Desligadas", criação, edição e eliminação, **botões para subir e descer** dentro do nível, ativar/desativar, **"Testar"** sobre os últimos 200 movimentos (mostra o que mudaria) e **"Aplicar aos por categorizar"**. | • "Testar" nunca altera dados.<br>• Nunca há duas regras para o mesmo caso: criar uma repetida abre a que já existe.<br>• "Aplicar" usa só as regras, nunca o histórico, e só mexe em movimentos confirmados com `categorySource: uncategorized`.<br>• "Aplicar" mostra primeiro a lista do que muda e só grava depois de confirmado. Escreve uma entrada em `audit/` antes de mudar o primeiro; se for recusada, nada muda.<br>• Interrompido a meio, o que já mudou fica certo e o resto aplica-se de novo. |
| **RF-FIN-27** | **App — edição rápida**: lista de regras com pesquisa e um interruptor para ativar ou desativar; criar uma regra a partir de um movimento. | • A edição completa fica no Hub. |

## E4 — Cartões de crédito

### US-FIN-12 — Imputar os gastos do cartão ao mês em que pago o extrato · `M` · R1

**Como** dono, **quero** que as compras com cartão contem no mês do pagamento do extrato **para** que os relatórios mensais reflitam quando o dinheiro sai de facto.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-28** | `accountingMonth` de um movimento num cartão é calculado pela regra de [credit-card-cycle.md](04-domain/credit-card-cycle.md): dia ≤ fecho (15) → extrato desse mês; caso contrário → extrato do mês seguinte; mês do pagamento (16 > 15) = mês do fecho. `transactionDate` mantém a data real. | • 15/01 → janeiro; 16/01 → fevereiro; 18/12/2025 → janeiro de 2026 (Gherkin CC-01…04). |
| **RF-FIN-29** | **Extratos** criados automaticamente (`cardStatements/{accountId}_{YYYY-MM}`) com período 16 → 15, total líquido (despesas − créditos) e pagamentos. A dívida que o cartão já tinha entra no extrato em curso na data de abertura. | • O período de janeiro de 2026 vai de 16/12/2025 a 15/01/2026. |

### US-FIN-13 — Pagar ou adiantar e ver o plafond disponível · `M` · R1

**Como** dono, **quero** registar o pagamento antecipado e os adiantamentos a meio do ciclo **para** saber sempre quanto plafond tenho.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-30** | Um pagamento ou adiantamento (transferência para o cartão) é aplicado ao **extrato mais antigo com valor em dívida** (fechado primeiro, depois o aberto). O excedente fica como crédito no extrato aberto. O movimento guarda quanto foi para cada extrato, e o formulário mostra-o antes de gravar. Uma transferência **a partir** de um cartão é recusada. | • Um adiantamento a meio do ciclo reduz o "em dívida" do extrato aberto.<br>• Eliminar ou desfazer um pagamento repõe exatamente o que cada extrato tinha. |
| **RF-FIN-31** | **Plafond disponível** = limite + saldo (o saldo do cartão é negativo quando há dívida). Aviso visual quando a utilização passa de 80%. | • Limite 1 000,00 € e dívida 250,00 € → disponível 750,00 €. |

### US-FIN-14 — Fecho a dia 15/16 com lembrete · `M` · R1

**Como** dono, **quero** um lembrete no dia do pagamento com o valor a pagar **para** pagar o extrato a tempo.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-32** | Estados do extrato: `open` → `closed` (depois do dia de fecho) → `paid` (nada em dívida). Um crédito que sobra num extrato abate nos seguintes. O estado é calculado, por isso está certo mesmo sem abrir a app no dia do fecho. Ver o diagrama de estados. | • Um extrato com total ≤ 0 (só créditos) passa diretamente a `paid` no fecho. |
| **RF-FIN-33** | **Lembrete no dia de pagamento de cada cartão** (dia 16 nos cartões 15/16; notificação local às 09:00): "Extrato {cartão}: {valor} € a pagar". Também aparece em "Por pagar" no ecrã inicial, depois do fecho e até o extrato estar pago. | • Não há lembrete se o extrato já estiver pago (adiantamento total antes desse dia).<br>• Tocar na notificação abre o cartão, depois do desbloqueio. |
| **RF-FIN-34** | **Créditos no cartão**: cashback (ex.: Cartão A, ~dia 16) é uma receita com a categoria "Cashback & Juros"; devoluções são receitas com a categoria "Devoluções"; anulações de comissões são receitas com a categoria "Devoluções". Todos reduzem a dívida e o total líquido do extrato do seu mês. | • O cashback conta como rendimento no mês de imputação. |

## E5 — Round Up

### US-FIN-15 — Espelhar o arredondamento das corretoras · `M` · R1

**Como** dono, **quero** que as despesas pagas com os cartões da Corretora A ou da Corretora B calculem o arredondamento **para** acompanhar o que é investido automaticamente.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-35** | `roundUpCents = (ceil(valor / passo) × passo − valor) × multiplicador`, só em **despesas**, com método de Round Up ativo e sem desativação pontual. Passo de 1 € e multiplicador ×1 no MVP. | • Passa 100% de `finance-round-up.json` (6,20 € → 0,80 €; 10,00 € → 0,00 €). |
| **RF-FIN-36** | A conta é debitada em **valor + Round Up**; o Round Up é **neutro** (investimento) e soma às contribuições da carteira de destino (`kind: roundUp`), em `summaries.roundUpCents` e em `investedCents`. | • O gasto do mês conta apenas o valor da despesa. |
| **RF-FIN-37** | Interruptor **"Sem Round Up"** por transação e total de Round Up do mês visível na carteira e no dashboard. | • Editar o valor recalcula o Round Up. |

## E6 — Resumos, dashboards e património

### US-FIN-16 — Ver o resumo do mês no telemóvel · `M` · R1

**Como** dono, **quero** ver logo ao abrir a app os saldos, o mês e o que está pendente **para** decidir sem abrir o Hub.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-38** | **Ecrã inicial**: botão de registo rápido em destaque; saldos das contas (carrossel) e plafond dos cartões; resumo do mês (rendimentos, gastos, taxa de poupança, atividades); **Pendentes** (recorrentes, ponte, extratos por pagar); próximos alertas (≤ 7 dias). **Disponível** = numerário + contas à ordem não arquivadas. | • Carrega em < 1 s a partir da cache.<br>• Lê no máximo 2 resumos mensais (o mês em curso e o anterior) e nunca a lista de movimentos do mês.<br>• Lê os dados de apoio (contas, categorias, comerciantes…) da cópia no telemóvel e pede ao servidor só o que mudou, incluindo noutro aparelho. |
| **RF-FIN-76** | O ecrã inicial segue as regras comuns dos ecrãs **"Hoje"** ([castros-hub 08-daily-dashboards](https://github.com/castros-labs/castros-hub/blob/main/docs/08-daily-dashboards.md)): primeiro **Atenção** (no máximo 3 pendentes, com "Ver todos", e alertas dos próximos 7 dias; "Nada pendente" quando vazio), depois saldos, o mês em curso comparado com o mesmo dia do mês anterior (rendimentos, gastos, taxa de poupança, 3 categorias com mais gastos) e o investimento (Round Up do mês; Desafio da semana a partir da R4); cartões reordenáveis e escondíveis exceto "Atenção"; um botão esconde os valores deste ecrã ("•••"). | • Cada número abre a lista filtrada.<br>• Mantém o limite de leituras do RF-FIN-38.<br>• Um mês gravado sem os totais por dia mostra os números sem comparação.<br>• A escolha de esconder os valores fica no telemóvel. |

### US-FIN-17 — Dashboards completos no Hub · `M` · R1/R4

**Como** dono, **quero** dashboards no browser **para** analisar a evolução com calma.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-39** | Widgets do dashboard: saldos e plafonds; rendimentos vs. gastos (12 meses); taxa de poupança; gastos por grupo e por categoria (mês/ano); atividades (Segunda Mão: lucro líquido); Round Up; (R4) património vs. objetivo; carteira (investido vs. valor e mais-valia); Desafio; Calculadora; terceiros; garantias e veículos (contagem regressiva). | • Cada widget indica o período e a data de atualização. |
| **RF-FIN-40** | Todos os agregados vêm de `summaries/*`, `cardStatements/*` e `netWorthSnapshots/*`; os detalhes só são lidos ao abrir um *drill-down*. | • O dashboard anual lê ≤ 30 documentos (RNF-02). |
| **RF-FIN-41** | **Drill-down**: clicar numa categoria ou num mês abre a lista filtrada de movimentos. | • Os filtros ficam no URL (partilháveis entre separadores). |
| **RF-FIN-89** | **Exportar CSV** (Hub): descarrega a lista de movimentos tal como está no ecrã, com os filtros e a pesquisa, ou só os selecionados. Funciona sem rede. Colunas: data, estado, tipo, comerciante, descrição, categoria, conta, conta de destino, método, valor, Round Up, por conta de, parte da outra pessoa, a minha parte, mês em que conta e notas. | • Abre direto no Excel em português: UTF-8 com BOM, separador `;`, vírgula decimal, datas `dd/MM/yyyy`.<br>• O valor tem o sinal do ecrã, e a soma de "A minha parte" é igual ao total da lista.<br>• Um texto que comece por `=`, `+`, `-` ou `@` nunca é executado como fórmula.<br>• O Hub avisa que o ficheiro não vai cifrado. |

### US-FIN-18 — Acompanhar o património face aos objetivos anuais · `M` · R4

**Como** dono, **quero** ver o património líquido mês a mês em € e em % do objetivo **para** saber se estou no caminho certo.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-42** | **Património líquido** = liquidez + fundo de emergência + ETFs (valor de mercado) + planos geridos + CA + PPR próprios − dívida dos cartões (± terceiros, se ativado). Ver [net-worth-and-dashboards.md](04-domain/net-worth-and-dashboards.md). | • Os PPR de acompanhamento (Familiar A / Familiar B) nunca entram. |
| **RF-FIN-43** | **Snapshot mensal** gravado na primeira abertura de um mês novo (refere-se ao mês anterior). | • Idempotente: um único snapshot por mês. |
| **RF-FIN-44** | **Objetivos anuais** de património, com progresso em € e em %. | • Sem objetivo definido, mostra apenas a evolução. |

## E7 — Investimentos

### US-FIN-19 — Registar compras e vendas de ETFs · `M` · R4

**Como** dono, **quero** registar cada compra com quantidade, preço e comissões **para** ver o custo médio, o capital investido e a mais-valia.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-45** | **Trade**: data, carteira (plataforma), instrumento (ticker livre, ex.: `VWCE.DE`), lado (compra/venda), quantidade (×10⁶), preço unitário (×10⁶), comissões, origem (`manual`, `challenge`, `opening`…), notas. | • Quantidades fracionárias até 6 casas decimais. |
| **RF-FIN-46** | Um trade (exceto `opening`) gera uma transação `investment` na conta da corretora (débito na compra, crédito na venda), ligada por `tradeId`. | • O dinheiro na corretora desce exatamente o total do trade. |
| **RF-FIN-47** | **Posições** calculadas pelo **custo médio**: quantidade, custo de aquisição, mais-valia realizada (vendas) e latente (cotação). | • Passa 100% de `finance-holdings.json`. |

### US-FIN-20 — Valorização automática das posições · `M` · R4

**Como** dono, **quero** que as cotações se atualizem todos os dias **para** ver o valor atual sem abrir a corretora.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-48** | A app mantém `finance/market.activeTickers` com os tickers de quantidade > 0 (RF-HUB-26). | • Uma venda total remove o ticker; uma nova compra volta a adicioná-lo. |
| **RF-FIN-49** | Valor de mercado = quantidade × última cotação (`quotes/{ticker}`), com a data da cotação visível e o estado "desatualizada" (> 3 dias úteis) (RF-HUB-28). | • Sem cotação, mostra o custo e "sem cotação". |

### US-FIN-21 — Acompanhar planos geridos (Pie, Cashback investido, Round Up) · `S` · R4

**Como** dono, **quero** acompanhar os planos em que a corretora investe por mim **para** incluí-los no património sem registar cada fração.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-50** | Carteiras do tipo `pie`, `investedCashback` e `roundUp` são **planos geridos**: contribuições (automáticas do Round Up ou manuais) e **atualizações manuais do valor** (`currentValueCents`, `lastValueUpdateOn`). | • A mais-valia é o valor atual menos as contribuições. |
| **RF-FIN-51** | **Cashback investido**: registo mensal "Cashback investido recebido X €" = receita "Cashback & Juros" na conta da corretora + contribuição para a carteira Cashback investido (o mesmo batch). | • O Cashback investido conta como rendimento e como investido. |

## E8 — Certificados de Aforro e PPR

### US-FIN-22 — Gerir os Certificados de Aforro por lote · `M` · R4

**Como** dono, **quero** registar cada subscrição de CA e os juros trimestrais **para** separar o capital dos juros acumulados.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-52** | **Lote**: série (F), data de subscrição, capital, unidades (opcional), conta de origem. A subscrição gera uma transação `investment` da conta de origem para a conta `savingsCertificates`. O período de carência (3 meses) fica assinalado. | • `gracePeriodEndsOn` = subscrição + 3 meses. |
| **RF-FIN-53** | **Lembrete trimestral por lote**, nas datas subscrição + 3, 6, 9… meses. | • Um lote subscrito a 31/01 tem a 1.ª capitalização a 30/04 (fim de mês ajustado). |
| **RF-FIN-54** | Registo da capitalização: **juro líquido** (de IRS a 28%) **ou** saldo atual do AforroNet, e a app calcula a diferença. Separação capital / juros. Os juros são **valorização** (património), não rendimento mensal. | • Introduzir o saldo 1 012,34 € com o saldo anterior 1 005,00 € regista um juro de 7,34 €. |

### US-FIN-23 — Acompanhar o PPR e os PPR dos meus pais · `M` · R4

**Como** dono, **quero** registar as entregas fixas do meu PPR e acompanhar as entregas dos PPR de familiares **para** ver o capital e o valor atual.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-55** | **Plano PPR** com entrega mensal fixa → modelo recorrente pendente (`investment` da conta à ordem para a conta `ppr`). Soma automática do capital investido. | • Confirmar a entrega aumenta `investedCents`. |
| **RF-FIN-56** | **Lembrete no dia 28** para registar o juro ou atualizar o valor (a app calcula o juro pela diferença). | • O lembrete desaparece quando o valor do mês é registado. |
| **RF-FIN-57** | **Planos de acompanhamento** (`trackingOnly`: PPR Familiar A, PPR Familiar B): checklist mensal de entregas (feita/não feita) e valor opcional. **Sem movimentos** nas minhas contas e **fora do património**. | • Mostra o total entregue no ano por plano. |

## E9 — Desafio e Calculadora de Alocação

### US-FIN-24 — Desafio das 52 semanas · `M` · R4

**Como** dono, **quero** acompanhar o desafio progressivo por mês **para** cumprir a meta anual de investimento.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-58** | Desafio anual com **meta configurável** (1 000 € por defeito) e carteira de destino (`kind: challenge`). | • Pode ser criado a meio do ano. |
| **RF-FIN-59** | Semana *n* = `n × meta / 1378`; a semana pertence ao mês do *n*-ésimo domingo do ano; o alvo mensal é a soma das suas semanas. O resíduo de arredondamento ao cêntimo é absorvido pela **semana 52, que cai sempre em dezembro**, para que a soma do ano seja exatamente a meta, qualquer que seja o valor configurado. | • 2026 com 1 000 €: janeiro = semanas 1–4 = **7,26 €**; março = semanas 9–13 = **39,91 €**.<br>• Meta não redonda (1 234,57 € em 2028): a soma dos 12 meses é exatamente 1 234,57 € (`finance-challenge.json`). |
| **RF-FIN-60** | Por mês: checkbox **"Feito"** (ligação opcional aos trades `source: challenge`), acumulado, valor atual (posições da carteira × cotações) e lucro/prejuízo em € e %. | • Marcar "Feito" sem trades pede confirmação. |

### US-FIN-25 — Calculadora de fim de mês · `M` · R4

**Como** dono, **quero** saber no fim do mês quanto posso reforçar nos ETFs **para** investir o excedente sem mexer no que preciso.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-61** | Entradas: saldo atual das contas com buffer definido (ex.: 500 € cada) e **compromissos mensais** configuráveis (Desafio do mês, se não estiver feito; Fundo de Emergência; CA; PPR; outros). | • O compromisso do Desafio vem automaticamente do alvo do mês corrente. |
| **RF-FIN-62** | Saída: excedente por conta (saldo − buffer, **pode ser negativo**, como no Excel), excedente bruto, total de compromissos e **disponível para ETFs** (negativo = **défice**, a vermelho). | • Passa 100% de `finance-allocation.json`. |

## E10 — Garantias

### US-FIN-26 — Registar garantias e guardar a fatura só quando quero · `M` · R4

**Como** dono, **quero** registar as garantias e anexar a fatura quando faz sentido **para** não perder prazos de reclamação.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-63** | Campos: produto, loja, data de compra, prazo em meses (36 por defeito, editável: ex.: 60 com extensão de garantia da loja), valor, **proprietário** (texto livre: "Eu", "Familiar A"…), ligação opcional à despesa e notas. | • `warrantyMonths` entre 1 e 240. |
| **RF-FIN-64** | `expiresOn` = data de compra + prazo (fim de mês ajustado). Estado: **Dentro** · **Falta pouco** (< 90 dias) · **Fora**. Alerta 30 dias antes. | • Compra a 31/08/2026 com 6 meses expira a 28/02/2027. |
| **RF-FIN-65** | A checkbox **"Anexar fatura"** pede o ficheiro (câmara ou ficheiro) e envia-o pela fila de uploads para `Finance/Warranties/{ano}/` (RF-HUB-11…17). Sem a checkbox, nada é pedido. | • Até o upload terminar, a garantia mostra "Fatura pendente". |
| **RF-FIN-66** | No registo de uma despesa, a opção **"Tem garantia"** cria a garantia pré-preenchida (produto = descrição, loja = entidade, data, valor). | • A garantia fica ligada à transação (`warrantyId` / `transactionId`). |

## E11 — Veículos e alertas

### US-FIN-27 — Prazos dos veículos (meus e de familiares) · `M` · R4

**Como** dono, **quero** acompanhar IUC, seguro, inspeção e manutenção de vários veículos **para** não falhar prazos.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-67** | Veículos com nome, proprietário (`self` / `other` + free label) e matrícula opcional. | • Só os veículos `self` sugerem criar despesa ao marcar um prazo como feito. |
| **RF-FIN-68** | Prazos por veículo: `iuc`, `insurance`, `inspection`, `maintenance` (km opcional), com recorrência em meses (12 por defeito). | • Pode haver mais do que um prazo do mesmo tipo (ex.: manutenção aos 6 meses). |
| **RF-FIN-69** | **"Marcar como pago/feito"**: regista `lastDoneOn`, avança `dueDate` pela recorrência e, opcionalmente, cria a despesa (categoria Veículos). | • O prazo seguinte fica agendado no mesmo batch. |
| **RF-FIN-70** | Contagem regressiva no dashboard a partir dos **90 dias**; notificações aos **30, 15 e 7 dias**. | • Um prazo vencido aparece a vermelho até ser marcado. |

### US-FIN-28 — Todos os lembretes no sítio certo · `M` · R4

**Como** dono, **quero** receber os lembretes no telemóvel **para** não depender de abrir a app.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-71** | Catálogo de alertas da Finance (ver [warranties-vehicles-alerts.md](04-domain/warranties-vehicles-alerts.md#alert-catalogue)): notificações **locais descritivas** no Android, reconstruídas no arranque, e itens em `notifications/main/schedule` (sem texto) para o Web Push genérico (RF-HUB-30). | • Os alertas funcionam em modo de avião.<br>• Reinstalar a app restaura todos os alertas no primeiro arranque. |

## E12 — Ponte com o castro's tech (consumidor)

### US-FIN-29 — Confirmar o dinheiro do hobby com 1 toque · `M` · R2

**Como** dono, **quero** ver os pagamentos de WO e as compras do hobby como pendentes **para** manter os saldos certos sem misturar o resultado do hobby com as minhas finanças.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-72** | **Caixa da ponte** (app: secção em Pendentes; Hub: página "Ponte"): lista dos eventos `pending`, confirmação com 1 toque (transação neutra "castro's tech" na conta mapeada) ou "Ignorar", para o que já foi registado à mão. No Início, uma só linha com o número de eventos. **Só com rede**: sem ela, a lista vê-se com os botões desligados. Um lembrete às 09:00 do dia seguinte, se ainda houver eventos por confirmar. Detalhes em RF-HUB-19…22. | • O mesmo evento confirmado em dois aparelhos, ou duas vezes no mesmo, conta uma só vez.<br>• Se o valor, a data ou a origem mudaram na Tech desde que o dono viu o evento, nada é gravado e aparece o novo valor.<br>• Um evento com data anterior à abertura da conta é recusado: o saldo de abertura já inclui esse dinheiro.<br>• Ignorar pede confirmação e não se desfaz.<br>• Confirmar várias de uma vez é possível no Hub (seleção múltipla). |
| **RF-FIN-73** | **Mapeamento `fundingKey → conta`** nas definições (`finance/main.fundingKeyMap`). Uma chave sem mapeamento, ou com uma conta arquivada, pede a conta no momento e propõe guardar o mapeamento ("Usar sempre esta conta"). A lista completa está em Mais → "Contas do castro's tech". Num movimento já confirmado, **"Mudar conta"** corrige um engano; o valor, a data e a categoria corrigem-se na Tech. | • Se a conta mapeada for um cartão, aplicam-se as regras de extrato e de mês de imputação.<br>• Mudar o mapeamento não altera os movimentos já confirmados.<br>• Um estorno vai sempre para a conta onde o movimento original está.<br>• Mudar a conta acerta os dois saldos, o mês e os extratos. |

## E13 — Segurança da app

### US-FIN-30 — Proteger as minhas finanças no telemóvel · `M` · R0/R1

**Como** dono, **quero** que a app exija biometria e não deixe tirar screenshots **para** proteger os saldos se alguém pegar no telemóvel.

| RF | Descrição | Critérios de aceitação |
|---|---|---|
| **RF-FIN-74** | **Biometria obrigatória** (com o PIN/padrão do dispositivo como alternativa) ao abrir a app e após **2 minutos** em segundo plano. | • Sem biometria configurada no dispositivo, exige o PIN do sistema. |
| **RF-FIN-75** | **`FLAG_SECURE` sempre ativo** (sem screenshots nem gravação, conteúdo oculto nas apps recentes). Os logs do Crashlytics **nunca** incluem valores, entidades ou descrições. | • Um teste de lint proíbe interpolar campos de transações em `log()` e `recordError()`. |
