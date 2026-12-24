# Ambientes Dev e Prod, pipeline de implantação e app (V-01, V-05 e V-06)

Continuação do [setup-seguranca-acesso.md](setup-seguranca-acesso.md). No backlog, este guia cobre a V-01 (workspace de produção), a V-05 (pipeline de implantação) e a V-06 (app). A V-04, integração do workspace com o Git, não está aqui e segue aberta. O nome do arquivo ficou da primeira versão. Até aqui existe um workspace só, `Olist Analytics [Dev]`, e o leitor de teste entra nele como Visualizador. O objetivo agora é separar quem constrói de quem consome.

## 1. Desenho

| Ambiente | Workspace | Quem entra | Como o conteúdo chega |
|---|---|---|---|
| Desenvolvimento | `Olist Analytics [Dev]` | Só quem desenvolve (Administrador) | Publicação pelo Desktop |
| Produção | `Olist Analytics [Prod]` | Ninguém além do administrador | Pipeline de implantação, nunca pelo Desktop |
| Consumo | App do workspace de produção | Grupo `sg-olist-regional-managers` | Atualização do app depois de cada implantação |

Três regras que esse desenho mostra:

1. Leitor não entra em workspace. Ele recebe o app.
2. Nada é publicado direto em produção. Toda mudança passa por Dev e é promovida.
3. A segurança por linha continua valendo dentro do app, porque ela mora no modelo.

O pipeline tem dois estágios, Development e Production. Um estágio de teste no meio faz sentido quando há mais gente validando; aqui seria um terceiro workspace sem ninguém para usar. A quantidade de estágios não pode ser mudada depois de criado o pipeline.

### O que a implantação copia e o que não copia

| Copia | Não copia |
|---|---|
| Definição do modelo (tabelas, medidas, papéis e seus filtros) | Os dados |
| Relatório e suas páginas | Credencial da fonte de dados |
| Fonte de dados e parâmetros | Membros dos papéis de RLS |
| Ligação do relatório com o modelo do mesmo estágio | Agendamento de atualização |
| | Permissões do workspace, conteúdo e configuração do app |

Por isso, depois da primeira implantação, produção precisa de quatro configurações feitas à mão (passo 4). Elas são feitas uma vez e as implantações seguintes não mexem nelas.

## 2. Pré-requisitos

- Workspace `Olist Analytics [Dev]` com o modelo e o relatório publicados (feito).
- Ser administrador desse workspace (feito).
- Capacidade: cada estágio precisa de um workspace em capacidade do Fabric. A avaliação atende.

## 3. Criar o pipeline e promover (V-05)

Os rótulos estão em inglês, como na documentação. Na sua tela em português podem aparecer traduzidos.

1. Em app.powerbi.com, abra o workspace `Olist Analytics [Dev]` e clique em **Create deployment pipeline**. Se não achar o botão, use o menu **Workspaces > Deployment pipelines > New pipeline**.
2. Nome: `Olist Analytics`. Descrição: "Promotes the Olist model and report from development to production". Avance.
3. Na tela de estágios, **apague o estágio Test** e deixe só **Development** e **Production**. Crie.
4. No estágio **Development**, escolha `Olist Analytics [Dev]` e confirme no botão verde com o visto. O estágio passa a listar o modelo e o relatório.
5. Em outra aba, crie o workspace de produção: **Workspaces > Novo workspace**, nome `Olist Analytics [Prod]`, descrição "Olist portfolio case: production workspace", tipo de licença **Fabric Trial**. Ele fica vazio.
6. De volta ao pipeline, atualize a página. No estágio **Production**, escolha `Olist Analytics [Prod]` e confirme no botão verde. Um workspace só pode ocupar um estágio, então o de Dev não serve aqui.
7. Com o estágio Production selecionado, a parte de baixo da tela mostra **Deploy from Development**. Marque o modelo semântico e o relatório e clique em **Deploy**. Escreva uma nota, por exemplo "First release: model 17 MB, RLS roles, three report pages".

Print: `img\service-pipeline-first-deploy.png`, com os dois estágios e o sinal de que estão iguais.

## 4. Configurar produção (V-01 e V-05)

No workspace `Olist Analytics [Prod]`, no modelo semântico `OlistAnalytics`:

1. **Credencial.** Configurações > Credenciais da fonte de dados > Editar credenciais. Método **Básico**, usuário `pbi_service_reader`, a mesma senha usada em Dev, privacidade **Organizacional**. A senha não vai para o repositório nem para o chat.
2. **Dados.** Clique em **Atualizar agora** e confirme no histórico que concluiu. Sem isso o relatório de produção abre vazio.
3. **Agendamento.** Em Atualização agendada, ligue uma atualização por dia, em um horário depois da carga. Uma por dia basta: os dados só mudam quando o `pl_orchestrate_load` roda, e cada atualização acorda o banco gratuito e gasta da cota mensal.
4. **Papéis.** Mais opções (...) > Segurança. Em `Regional Manager`, adicione o grupo `sg-olist-regional-managers` e salve.

Depois, tire o leitor do ambiente de desenvolvimento: no workspace `Olist Analytics [Dev]`, em **Gerenciar acesso**, remova o grupo `sg-olist-regional-managers`. Em produção ele não é adicionado ao workspace. O acesso vem só pelo app.

## 5. Publicar o app (V-06)

Existem dois tipos de app no Service. O app de workspace é um por workspace e só mostra mudanças quando alguém clica em atualizar o app. O org app é um item mais novo, pode haver vários por workspace e mostra as mudanças assim que são salvas. Aqui vale o app de workspace, porque a publicação explícita é mais um ponto de controle entre a implantação e o leitor.

1. No workspace `Olist Analytics [Prod]`, clique no botão de criar app na barra do workspace.
2. Configuração: nome `Olist Analytics`, descrição "Sales, delivery and satisfaction of the Olist marketplace, 2016 to 2018".
3. Conteúdo: adicione o relatório `OlistAnalytics`.
4. Público: renomeie o público padrão para `Regional Managers` e adicione o grupo `sg-olist-regional-managers`. Não marque acesso para a organização inteira.
5. Publique e copie o link do app.

## 6. Testar

| Teste | Como | Esperado |
|---|---|---|
| Leitor vê o app | Janela anônima, login `manager.southeast`, abrir o link do app | Relatório abre com as três páginas |
| RLS vale no app | Página Executive Overview, ano 2018 | R$ 4,89 Mi, só Southeast, insight por regra |
| Leitor não vê Dev | No mesmo login, procurar o workspace `Olist Analytics [Dev]` | Não aparece |
| Leitor não vê o workspace de Prod | Idem para `Olist Analytics [Prod]` | Não aparece, só o app |

Prints: `img\service-app-manager-southeast.png` e `img\service-app-audience.png`. O domínio do tenant aparece nessas telas e é coberto antes do commit.

### Resultado (23/12/2026)

| Passo | Resultado | Evidência |
|---|---|---|
| Primeira implantação | Modelo e relatório iguais nos dois estágios, "Successful deployment" | `img/service-pipeline-first-deploy.png` |
| Público do app | Só o grupo `sg-olist-regional-managers`, organização inteira desmarcada | `img/service-app-audience.png` |
| `manager.southeast` no app | R$ 4,89 M e 38 mil pedidos em 2018, só Southeast, insight por regra | `img/service-app-manager-southeast.png` |

Os valores são os mesmos do teste no workspace de desenvolvimento, agora com o modelo de 17 MB e o acesso vindo só pelo app. O link do app não fica no repositório, porque ele traz o identificador do tenant.

## 7. Ciclo de uma mudança

Para mostrar o fluxo completo uma vez:

1. No Desktop, faça uma mudança pequena e visível e publique em `Olist Analytics [Dev]`.
2. Abra o pipeline. O estágio Production passa a indicar que está diferente de Development. Use a comparação para ver o que mudou.
3. Clique em **Deploy** para produção, com uma nota.
4. No workspace de produção, clique em **Update app**.
5. Recarregue o app com o login do leitor e confira a mudança.

Print: `img\service-pipeline-compare.png`, com a tela de comparação antes da implantação.

### Resultado (23/12/2026)

Mudança de teste: o fatiador de ano da Executive Overview foi deslocado e o relatório republicado em Dev.

| Etapa | O que apareceu | Evidência |
|---|---|---|
| Depois de publicar em Dev | Estágio Production marcado com "Items not the same as source"; relatório "Different from source" e modelo "Same as source" | `img/service-pipeline-compare.png` |
| Implantação | Só o relatório foi selecionado e implantado, com a nota "Filter place change" | |
| Atualização do app | O fatiador apareceu na nova posição no app de produção | |

O pipeline identificou que só o relatório mudou, então o modelo de produção não foi tocado e não precisou de nova atualização de dados. A mudança de teste foi desfeita em seguida pelo mesmo caminho.

Também conferido: credencial do modelo de Dev atualizada depois da troca de senha do `pbi_service_reader`, atualização diária agendada em produção e grupo de leitores removido do workspace de Dev.

## 8. O que este case simplifica

- **Um banco só.** Dev e Prod leem o mesmo `sqldb-olist`. Em um projeto com dois bancos, o estágio de produção teria uma regra de implantação (Deployment rules > Data source rule) trocando o servidor e o banco, ou parâmetros no modelo com uma regra de parâmetro. Regras não podem ser criadas no estágio de desenvolvimento e só valem a partir da implantação seguinte.
- **Uma pessoa só.** Quem desenvolve é quem promove. Em equipe, o pipeline teria administradores separados dos desenvolvedores, e o workspace de produção não daria papel de Colaborador a quem desenvolve.
- **Capacidade de avaliação.** O pipeline exige capacidade do Fabric. Quando a avaliação acabar, os workspaces voltam para o modo Pro e o pipeline deixa de funcionar sem capacidade paga. O conteúdo publicado continua existindo.

## Fontes

Consultadas em 23/12/2026, em cópias armazenadas de 04 a 20/12/2026:

- Criar o pipeline: https://learn.microsoft.com/en-us/fabric/cicd/deployment-pipelines/get-started-with-deployment-pipelines
- O que a implantação copia: https://learn.microsoft.com/en-us/fabric/cicd/deployment-pipelines/understand-the-deployment-process
- Regras de implantação: https://learn.microsoft.com/en-us/fabric/cicd/deployment-pipelines/create-rules
- Org apps e apps de workspace: https://learn.microsoft.com/en-us/power-bi/explore-reports/org-app-items
