# Diário de uso de IA

Registro de cada uso relevante do Claude no projeto. Ele alimenta o balanço final (história C-04), que precisa mostrar onde a IA ajudou e pelo menos um caso em que ela errou.

## Como registrar

Copie o bloco abaixo para cada uso. Seja honesto no "ajuste humano": é a parte mais valiosa do case.

```markdown
### AAAA-MM-DD · <ID da história> · <tarefa em poucas palavras>
- **Ferramenta:** Claude (app / Claude Code / MCP do Power BI) e skill usada, se houver
- **Prompt (resumo):** o que foi pedido
- **Resultado:** o que a IA entregou
- **Ajuste humano:** o que foi corrigido, rejeitado ou validado, e como
- **Erro da IA?** sim/não. Se sim, qual e como foi detectado
- **Tempo estimado poupado:** ex.: 30 min
```

## Registros

### 2026-12-10 · F-01 · Esqueleto do repositório
- **Ferramenta:** Claude (projeto no claude.ai com acesso à pasta local)
- **Prompt (resumo):** criar a estrutura de pastas, README, .gitignore para PBIP, guia de configuração do Azure para a F-02 e instalar skills de Power BI
- **Resultado:** estrutura `infra/ pipelines/ sql/ powerbi/ docs/`, README inicial, `.gitignore`, `CLAUDE.md`, guia `docs/setup-azure-f02.md` com preços de fontes oficiais, três skills em `.claude/skills/`
- **Ajuste humano:** Foi necessária a mudança do nome do banco de dados que já existia, que a gente teve que alterar. Na parte da criação do data factory, a gente teve que mudar o script para ser rodado antes, para deletar por questões de permissão entre as configurações que foram aplicadas. 
- **Erro da IA?** Acredito que não houve nenhum erro no processo, só o nome que já havia sido utilizado e essa questão da permissão que a gente teve que ajustar. No restante, percorreu tudo de maneira correta até conseguir aceitar e fazer a conexão com o MCP do Power BI sem problemas. 
- **Tempo estimado poupado:** É um processo que eu não teria experiência para fazer. Provavelmente, ia demorar muito mais tempo seguindo algum tutorial e fazendo todas as etapas manualmente também. Com a ajuda da IA, a gente conseguiu automatizar grande parte do processo e toda a parte de configuração do Azure, em que consegui configurar o teste do começo ao fim e validar as informações. 

<!-- As entradas abaixo foram rascunhadas pelo Claude em 2026-12-11 a partir da conversa. Revise e ajuste com as suas palavras. -->

### 2026-12-11 · F-02 · Grupo de recursos, orçamento e grupo de ações
- **Ferramenta:** Claude (projeto no claude.ai), guia `docs/setup-azure-f02.md`
- **Prompt (resumo):** passo a passo de custo baixo para criar o grupo de recursos e o alerta de orçamento
- **Resultado:** guia com preços de fontes oficiais; `rg-olist-dev`, dois orçamentos de R$ 10 e o grupo de ações `ag-olist-dev`
- **Ajuste humano:** a criação do grupo de ações falhou porque o provedor `Microsoft.Insights` não estava registrado. O passo de registro estava no guia, mas só foi feito depois do erro
- **Erro da IA?** não
- **Tempo estimado poupado:** _preencher_

### 2026-12-11 · F-03 · Azure SQL Database gratuito
- **Ferramenta:** Claude (projeto no claude.ai), guia `docs/setup-azure-f03.md`
- **Prompt (resumo):** criar o banco na oferta gratuita com pausa automática, schemas e alerta de saldo
- **Resultado:** `sql-olist-dev-01` / `sqldb-olist`, schemas `stg`, `core` e `gold`, alerta em saldo gratuito < 10.000 s
- **Ajuste humano:** a primeira conferência dos schemas voltou vazia porque a conexão estava no banco `master`. Foi preciso trocar para `sqldb-olist` e rodar o script
- **Erro da IA?** sim, pequeno. O guia não avisou que a regra de alerta tem custo estimado de US$ 0,10 por mês. Detectado na tela de criação do alerta
- **Tempo estimado poupado:** _preencher_

### 2026-12-11 · F-04 · Claude conectado ao Power BI pelo MCP
- **Ferramenta:** Claude Code no VS Code + Power BI Modeling MCP Server
- **Prompt (resumo):** conectar ao arquivo `teste-mcp` no Power BI Desktop e listar tabelas e colunas
- **Resultado:** conexão estabelecida e tabela `Vendas` listada com as duas colunas (print em `img/mcp-powerBi.png`)
- **Ajuste humano:** o arquivo de configuração já tinha outras preferências; o bloco `mcpServers` foi inserido sem apagar o restante. Aceite do EULA autorizado por mim
- **Erro da IA?** não
- **Tempo estimado poupado:** _preencher_

### 2026-12-11 · F-05 · Prova de conceito de ponta a ponta
- **Ferramenta:** Claude (projeto no claude.ai), guia `docs/setup-poc-f05.md`
- **Prompt (resumo):** levar um CSV do Data Lake até uma tabela do Azure SQL e ler no Power BI
- **Resultado:** `stolistdev0001`, `adf-olist-dev-01`, pipeline `pl_poc_csv_to_sql`; 5 linhas e total 830,14 no banco e no Power BI
- **Ajuste humano:** nome do storage trocado (o sugerido já existia); redundância corrigida de GRS para LRS; login Entra falhou no VS Code e os scripts foram rodados no editor de consultas do portal; linha vazia removida do mapeamento
- **Erro da IA?** sim. O guia mandava usar `TRUNCATE TABLE` no script de pré-cópia, mas a permissão dada ao Data Factory (`db_datawriter`) não permite `TRUNCATE`. O pipeline falhou com erro 2200 e a correção foi trocar por `DELETE FROM`. O guia também não previu a linha vazia de `_load_date` no mapeamento
- **Tempo estimado poupado:** _preencher_

Padronização dos nomes dos projetos e estrutura em inglês, uma vez que a ideia é ter um projeto no portfólio internacional. Então, refizemos o mapeamento dos pipelines e conjuntos de dados para inglês. 

### 2026-12-18 · M-02 · Relações do modelo e tabela de datas
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem do Power BI, atuando nos arquivos TMDL com o Desktop fechado
- **Prompt (resumo):** criar as relações do modelo estrela e marcar a tabela de datas
- **Resultado:** 16 relações muitos para um em direção única (uma inativa, pela data da avaliação), `Date` marcada como tabela de datas, diagrama em `docs/img/model-relationships.png` e posição das tabelas reorganizada na exibição de modelo
- **Ajuste humano:** conferência no Power BI Desktop (relações, tabela de datas e receita por ano batendo com o banco) e pedido para reorganizar a disposição das tabelas
- **Erro da IA?** não
- **Tempo estimado poupado:** _preencher_

### 2026-12-18 · M-03 · Medidas base
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem do Power BI, conectado ao modelo aberto no Desktop
- **Prompt (resumo):** criar as medidas base em inglês e validar cada uma contra o gold
- **Resultado:** tabela `Key Measures` com 14 medidas em quatro pastas, todas com descrição e formato; validação por consulta DAX registrada em `docs/setup-modelo-m03.md`
- **Ajuste humano:** revisão das medidas no Desktop e salvamento do projeto
- **Erro da IA?** pequeno. A primeira tentativa usou o nome `Measures` para a tabela, que é reservado pelo Power BI; a tabela ficou como `Key Measures`
- **Tempo estimado poupado:** _preencher_

### 2026-12-18 · M-04 · Receita real corrigida pelo IPCA
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem do Power BI, conectado ao modelo aberto no Desktop
- **Prompt (resumo):** propor e criar a medida de receita corrigida pela inflação
- **Resultado:** medidas `Real Revenue` (a preços de dezembro de 2018) e `Inflation Effect`; conta de novembro de 2017 aberta em `docs/setup-modelo-m04.md`
- **Ajuste humano:** conferência manual do mês e dos totais no Desktop
- **Erro da IA?** não
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · M-07 · Organização do modelo
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem do Power BI
- **Prompt (resumo):** organizar o modelo em lote e renomear as colunas visíveis para nomes de negócio
- **Resultado:** 75 ajustes de coluna (chaves, identificadores e valores ocultos, agregação padrão, ordenação, categorias de mapa, formatos) e 55 colunas renomeadas; as 16 medidas mantiveram os mesmos valores
- **Ajuste humano:** conferência no Desktop e aprovação da renomeação
- **Erro da IA?** não
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · M-08 · Descrições do modelo
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem do Power BI, nos arquivos TMDL com o Desktop fechado
- **Prompt (resumo):** descrever tabelas, colunas e medidas em inglês
- **Resultado:** descrição nas 10 tabelas de dados, nas 16 medidas e em todas as colunas visíveis, mais chaves e identificadores principais (78 colunas)
- **Ajuste humano:** _preencher após a revisão dos textos_
- **Erro da IA?** não
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · M-05 · Grupo de cálculo de inteligência de tempo
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem do Power BI, conectado ao modelo aberto no Desktop
- **Prompt (resumo):** criar o grupo de cálculo com acumulado no ano, ano anterior e variação, e validar sobre mais de uma medida
- **Resultado:** grupo `Time Intelligence` com os itens `Current`, `YTD`, `PY`, `YoY` e `YoY %`; validação em `docs/setup-modelo-m05.md`
- **Ajuste humano:** teste em matriz no Desktop e perguntas sobre o conceito e sobre como criar à mão
- **Erro da IA?** sim, de diagnóstico. A primeira validação rodou enquanto o Desktop atualizava os dados, as tabelas responderam vazias e o Claude reportou um problema que não existia. Refeita depois da atualização, a validação passou
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · R-01 · Esboço das páginas e tema do relatório
- **Ferramenta:** Claude (projeto no claude.ai), com verificação de paleta por script
- **Prompt (resumo):** propor o layout de três páginas e gerar o tema JSON do relatório
- **Resultado:** `docs/setup-relatorio-r01.md`, `docs/img/report-wireframe.png` e `powerbi/themes/olist-theme.json`; 10 medidas de comparação anual na pasta `Time Comparison`, validadas por DAX
- **Ajuste humano:** tema importado e aprovado no Desktop; pedido de uma camada de IA generativa no relatório, que virou a história R-08
- **Erro da IA?** sim, de instrução. O caminho indicado para importar o tema (guia Exibição) não existe na versão atual do Desktop
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · R-02 · Página Executive Overview
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem e arquivos PBIR gerados por script (`scripts/build_report_overview.py`); diretrizes de design das skills `powerbi-report-cli` (microsoft/skills-for-fabric) e `power-bi-report-design-consultation` (github/awesome-copilot)
- **Prompt (resumo):** montar a página executiva; depois, refazer com visual mais profissional a partir de um esboço aprovado
- **Resultado:** página com 26 visuais (faixa de cabeçalho com título dinâmico, cinco indicadores com variação e minigráfico, texto de insight, cinco análises), tema revisado e 30 medidas de apoio (período comparável, meta, rank, cores e textos)
- **Ajuste humano:** a primeira versão foi considerada simples demais; a segunda voltou com título invisível, valores cortados e minigráficos que não renderizavam, corrigidos na terceira rodada a partir dos prints
- **Erro da IA?** sim. A comparação inicial com 2017 inteiro (+20%) enganava, porque 2018 só tem dados até agosto; o correto, no mesmo período, é +137%. Também houve erros de formatação que só apareceram no Desktop
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · R-03 · Página Sales e navegação entre páginas
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem (modelo carregado dos arquivos TMDL, com o Desktop fechado) e arquivos PBIR gerados por script (`scripts/build_report.py`, que substitui o `build_report_overview.py` e gera todas as páginas)
- **Prompt (resumo):** montar a página de vendas no mesmo padrão visual e adicionar a navegação entre páginas
- **Resultado:** página Sales com 30 visuais (quatro indicadores, receita nominal e real ao longo do tempo, estados, formas de pagamento e tabela de categorias), parâmetro de campo `Revenue Basis`, quatro medidas de apoio, botões de navegação e fatiadores de ano e mês sincronizados nas duas páginas
- **Ajuste humano:** três rodadas a partir dos prints: botões desalinhados, itens dos fatiadores cortados (fatiador de categoria mais largo e com pesquisa) e a posição final do texto dos botões, medida à mão no Desktop
- **Erro da IA?** sim, de formatação. O botão nativo foi criado com altura menor que a mínima para centralizar o texto e precisou ser trocado por forma, texto e botão transparente. O título e a lista de sete estados não couberam no espaço previsto
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · R-04 · Página Delivery & Satisfaction e faixa de atraso na gold
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem (modelo aberto no Desktop para validar por DAX) e arquivos PBIR gerados por `scripts/build_report.py`
- **Prompt (resumo):** criar a faixa de atraso dos pedidos na camada gold e montar a página de entrega e satisfação
- **Resultado:** `sql/migrations/002_add_delay_band.sql` (colunas calculadas `delay_band` e `delay_band_order`), duas conferências novas no `920_check_gold.sql`, 11 medidas (nota por faixa de atraso, participação por faixa, rank de estados, cores e textos) e a página com 33 visuais; botão da terceira página nas três páginas. Guia em `docs/setup-relatorio-r04.md`
- **Ajuste humano:** execução do script no banco, conferência do 920, atualização do modelo e revisão dos prints
- **Erro da IA?** sim, dois, corrigidos antes da entrega ou no primeiro print. A medida da nota "no prazo" usava `Is Late = FALSE`, que em DAX também aceita valores em branco e incluía pedidos não entregues (4,24 em vez de 4,30). E o gráfico de nota por faixa saiu 6 px mais baixo que o necessário, escondendo a quinta barra
- **Tempo estimado poupado:** _preencher_

### 2026-12-19 · R-08 · Camada de IA generativa no relatório
- **Ferramenta:** Claude (projeto no claude.ai) para o desenho, o SQL, o JSON do pipeline e as medidas; Gemini (`gemini-3.8-flash`, chave gratuita do Google AI Studio) como modelo que escreve os textos a cada carga
- **Prompt (resumo):** ter no relatório um campo com análise gerada por IA, respondendo se a meta está sendo batida, refeito a cada carga e sem custo
- **Resultado:** `gold.ai_insights` e dois procedimentos (`sql/gold/320_gold_ai_insights.sql`), pipeline `pl_generate_ai_insights` com a chave lida do Key Vault pela identidade gerenciada, tabela `AI Insights` no modelo e faixa de insight que mostra o texto da IA na visão padrão e volta ao texto por regra quando há filtro. Guia em `docs/setup-relatorio-r08.md`
- **Ajuste humano:** criação do cofre, das permissões e do segredo, montagem e depuração do pipeline, conferência dos textos contra o relatório
- **Erro da IA?** sim, três. O guia trazia os nomes das funções do Key Vault em uma tradução que o portal não usa, o que atrasou a atribuição das permissões. O limite de saída de 1.000 tokens cortou um dos textos no meio da frase (o limite também conta o raciocínio do modelo); subiu para 4.000 e a gravação passou a recusar frase incompleta. E a atividade que lê o banco não tinha nova tentativa para o banco pausado
- **Tempo estimado poupado:** _preencher_

### 2026-12-20 · C-05 (parcial) · README com o estado atual e as páginas do relatório
- **Ferramenta:** Claude (projeto no claude.ai)
- **Prompt (resumo):** revisar o backlog contra o que foi feito e atualizar o README com o estado do projeto e os prints das três páginas
- **Resultado:** README reescrito com a seção do relatório (três capturas e os principais números), a camada de IA, os diagramas do pipeline e do modelo, o andamento por épico e o roteiro de reprodução; seção "Andamento" no backlog (30 de 72 histórias concluídas)
- **Ajuste humano:** capturas das páginas feitas à mão no Desktop
- **Erro da IA?** nenhum identificado até a revisão
- **Tempo estimado poupado:** _preencher_

### 2026-12-20 · R-06 · Acessibilidade, ordem de tabulação e dica de ferramenta
- **Ferramenta:** Claude (projeto no claude.ai), arquivos PBIR gerados por `scripts/build_report.py`
- **Prompt (resumo):** fechar a história de navegação, dica de ferramenta personalizada e acessibilidade nas três páginas
- **Resultado:** texto alternativo em todo visual com dado ou ação, ordem de tabulação na ordem de leitura, página oculta `Tooltip: detail` ligada aos gráficos de barras e contraste medido pela fórmula do WCAG, com duas cores de texto corrigidas. Checklist em `docs/setup-relatorio-r06.md`
- **Ajuste humano:** conferência da dica de ferramenta no Desktop
- **Erro da IA?** sim, um, corrigido antes da entrega: o gerador usava uma sintaxe de texto formatado que a versão do Python da máquina não aceita. Fica pendente o vermelho dos textos de alerta, com contraste 4,4 para um mínimo de 4,5
- **Tempo estimado poupado:** _preencher_

### 2026-12-21 · S-01, S-04, S-05, S-07, S-10, V-01 a V-03 · Controle de acesso por perfil e publicação no Service
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem (modelo aberto no Desktop)
- **Prompt (resumo):** implementar o controle de acesso por perfil de usuário e publicar o relatório no Power BI Service para impor a regra de verdade
- **Resultado:** matriz de acesso, tabela `gold.user_region_access`, tabela oculta `User Access` e três papéis de RLS no modelo (`All Data`, `Regional Manager` dinâmico e `Southeast Region` estático), usuário de banco só de leitura para o Service, workspace `Olist Analytics [Dev]` na capacidade de avaliação e teste com um leitor de verdade. Guia e resultados em `docs/setup-seguranca-acesso.md`
- **Ajuste humano:** execução dos scripts, criação do workspace, do usuário e do grupo no Entra, atribuição dos papéis e os testes no Desktop e no Service
- **Erro da IA?** sim, dois de processo. A tabela e os papéis foram criados com o Desktop aberto e não houve pedido claro para salvar na hora; o Desktop foi fechado e tudo precisou ser recriado. E o guia não dizia que, no "Exibir como", é preciso marcar o papel além do usuário. Acerto que vale registrar: o texto de IA é nacional e vazaria para um gestor regional, então a tabela de IA foi bloqueada nos papéis regionais
- **Tempo estimado poupado:** _preencher_

### 2026-12-22 · R-07 e P-01 · Linha de base de performance
- **Ferramenta:** Claude (projeto no claude.ai) lendo a exportação do Performance Analyzer e consultando o modelo pelo servidor MCP; DAX Studio para o tamanho das tabelas
- **Prompt (resumo):** medir o tempo dos visuais e o tamanho do modelo e apontar onde otimizar
- **Resultado:** `docs/performance/baseline.md`: nenhum visual acima de 1 segundo, um gráfico com DAX mais caro (`TREATAS` sobre `order_id` em texto) e identificadores em texto ocupando mais de 40% do modelo
- **Ajuste humano:** gravação no Performance Analyzer e medição no DAX Studio
- **Erro da IA?** nenhum identificado até a revisão
- **Tempo estimado poupado:** _preencher_

### 2026-12-23 · P-02 e P-03 · Redução do modelo e chave inteira do pedido
- **Ferramenta:** Claude (projeto no claude.ai) com o servidor MCP de modelagem; DAX Studio para as métricas
- **Prompt (resumo):** aplicar os cortes apontados na linha de base e explicar como ler as medições à mão
- **Resultado:** cinco colunas de texto sem uso removidas, hierarquias de atributo desligadas nas chaves, `order_key` inteiro na camada gold (`sql/migrations/003_add_order_key.sql`) substituindo `order_id` no modelo, guia `docs/performance/como-interpretar.md`
- **Ajuste humano:** execução dos scripts no banco, conferência do 920 e das páginas
- **Erro da IA?** estimativa inicial do ganho da chave inteira estava alta (10 MB, depois corrigida para cerca de 6 MB); nome de arquivo sugerido sem deixar claro que a extensão deveria ser `.vpax`
- **Tempo estimado poupado:** _preencher_

### 2026-12-23 · V-01, V-05 e V-06 · Ambientes Dev e Prod, pipeline de implantação e app
- **Ferramenta:** Claude (projeto no claude.ai), com consulta à documentação da Microsoft
- **Prompt (resumo):** montar os ambientes, a publicação controlada e o app para os leitores
- **Resultado:** `docs/setup-service-v04-v06.md`; pipeline de dois estágios, workspace de produção configurado, app com público restrito ao grupo de segurança e RLS conferido pelo app
- **Ajuste humano:** toda a execução no Power BI Service e os testes com o usuário leitor
- **Erro da IA?** o guia descrevia a tela antiga do pipeline (implantar em estágio vazio); na tela nova foi preciso criar o workspace de produção antes e atribuí-lo ao estágio. A IA também numerou as histórias de memória (V-04 a V-06) sem reler o backlog; o certo era V-01, V-05 e V-06, corrigido depois
- **Tempo estimado poupado:** _preencher_
