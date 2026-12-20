# Olist no Azure + Power BI + Claude

Case de portfólio: pipeline de dados 100% Azure com o dataset público da Olist, modelo semântico e relatório no Power BI Desktop, texto de análise gerado por IA a cada carga e uso documentado do Claude no desenvolvimento.

> Status em 20/12/2026: o caminho principal está pronto, dos arquivos brutos até o relatório de três páginas com a camada de IA. Faltam a revisão de performance, o controle de acesso, a publicação no Power BI Service e o documento final do case.

## Pergunta de negócio

Como evoluíram receita, prazo de entrega e satisfação dos clientes da Olist entre 2016 e 2018, em valores nominais e corrigidos pela inflação (IPCA)?

## O relatório

Três páginas com navegação por botões, filtros de ano e mês sincronizados e um título que muda com os dados. As comparações com o ano anterior usam sempre os mesmos meses, porque a base termina em agosto de 2018.

### Executive Overview

![Página Executive Overview](img/executive-overview.png)

De janeiro a agosto de 2018 a receita foi de R$ 7,39 milhões, 137% acima do mesmo período de 2017, enquanto a taxa de entregas atrasadas subiu de 3,5% para 7,7%.

### Sales

![Página Sales](img/sales.png)

Receita nominal e real lado a lado (corrigida pelo IPCA para preços de dezembro de 2018), com um seletor que troca a base do gráfico. São Paulo concentra 40,3% da receita.

### Delivery & Satisfaction

![Página Delivery & Satisfaction](img/delivery-satisfaction.png)

Pedidos entregues no prazo recebem nota média 4,30; os atrasados, 2,24. A nota cai a cada faixa de atraso e os estados do Norte e do Nordeste têm os piores prazos.

### Texto gerado por IA

A faixa "AI insight" de cada página é escrita por um modelo de linguagem (Gemini, com chave gratuita) no fim de cada carga. O banco calcula os indicadores agregados, o Data Factory envia só esses números ao modelo, com a chave lida do Key Vault pela identidade gerenciada, e grava a resposta em `gold.ai_insights`. Quando o leitor aplica um filtro, a faixa volta para um texto calculado por regra em DAX, que acompanha a seleção. Detalhes em [`docs/setup-relatorio-r08.md`](docs/setup-relatorio-r08.md).

## Arquitetura

![Arquitetura da fundação](docs/img/arquitetura-fundacao.png)

O diagrama mostra a fundação, validada de ponta a ponta. A explicação de cada peça, do fluxo dos dados e de como os serviços se autenticam está em [`docs/arquitetura.md`](docs/arquitetura.md).

| Camada | Serviço | Por quê |
|---|---|---|
| Ingestão e orquestração | Azure Data Factory | Pipelines gerenciados, cobrança por execução |
| Pouso | Azure Data Lake Storage Gen2 | Armazenamento barato com hierarquia de pastas |
| Transformação | Azure SQL Database (oferta gratuita), schemas `stg`, `core` e `gold` | Volume pequeno, transformação cabe em SQL, custo zero dentro do limite mensal |
| Segredos | Azure Key Vault | Nenhuma senha no código nem no pipeline |
| Semântica e relatório | Power BI Desktop (gratuito), formato PBIP (TMDL e PBIR) | Versionável no Git |
| IA no desenvolvimento | Claude + Power BI Modeling MCP | Cria medidas, relacionamentos e descrições direto no modelo |
| IA no relatório | Gemini, chamado pelo Data Factory | Texto de análise refeito a cada carga, sem custo |
| Publicação (planejada) | Power BI Service, workspaces Dev e Prod | Atualização agendada, integração Git e RLS imposto |

Um único pipeline, `pl_orchestrate_load`, executa a carga inteira: arquivos da Olist e séries do Banco Central para `stg`, procedimentos de `core` e `gold`, e por fim a geração dos textos de IA.

![Pipeline de orquestração](docs/img/orchestration-pipeline.png)

O modelo é um esquema estrela com quatro fatos e cinco dimensões, mais uma tabela de indicadores mensais (IPCA e dólar).

![Relacionamentos do modelo](docs/img/model-relationships.png)

As decisões e alternativas ficam em [`docs/adr/`](docs/adr/) e os custos em [`docs/custos.md`](docs/custos.md).

## Andamento

| Épico | Situação |
|---|---|
| Fundação (repositório, Azure, MCP, prova de ponta a ponta) | Concluído |
| Ingestão no Azure | Concluído no essencial; faltam o gatilho agendado e o monitoramento |
| Transformação no Azure SQL | Concluído no essencial (core, gold e orquestração); faltam as conferências dentro do pipeline e o dicionário de dados |
| Modelo semântico com Claude via MCP | Concluído no essencial; funções DAX e revisão de boas práticas em aberto |
| Relatório | Três páginas, navegação e camada de IA prontas; faltam acessibilidade e acabamento |
| Performance e saúde do modelo | A fazer |
| Controle de acesso | Desenho aceito ([ADR-0005](docs/adr/0005-controle-de-acesso.md)); implementação a fazer |
| Power BI Service e comparação com Fabric | A fazer |
| Documento do case | A fazer |

## Estrutura do repositório

```
.
├── infra/          Infraestrutura como código (Bicep) e notas de configuração do Azure
├── pipelines/      Definições do Azure Data Factory (pasta raiz da integração Git do ADF)
├── sql/            Scripts do Azure SQL: 00_setup, stg, core, gold, quality e migrations
├── powerbi/        Projeto Power BI (PBIP: .Report em PBIR e .SemanticModel em TMDL) e temas
├── docs/           Decisões (ADR), custos, diário de IA e guias de configuração
├── data/           Amostras locais (ignorada pelo Git)
├── img/            Capturas de tela do processo e do relatório
├── scripts/        Utilitários locais (ex.: gerador das páginas do relatório)
└── .claude/        Configuração do Claude Code (skills de terceiros ficam fora do Git)
```

## Como reproduzir

Cada etapa tem um guia passo a passo em [`docs/`](docs/), escrito para o portal do Azure.

1. Azure e ferramentas: `setup-azure-f02.md`, `setup-azure-f03.md`, `setup-mcp-f04.md`.
2. Ingestão: `setup-ingestao-a01.md`, `setup-ingestao-a03.md`, `setup-ingestao-a05.md`.
3. Transformação e orquestração: `setup-transformacao-t01.md`, `setup-transformacao-gold.md`, `setup-orquestracao-t06.md`. Os scripts de `sql/` rodam na ordem numérica e as conferências de `sql/quality/` devem voltar com diferença zero.
4. Camada de IA: `setup-relatorio-r08.md` (Key Vault, chave do modelo e pipeline).
5. Abrir `powerbi/OlistAnalytics.pbip` no Power BI Desktop, informar o servidor e atualizar os dados.

## Uso de IA

Todo uso relevante do Claude é registrado em [`docs/diario-ia.md`](docs/diario-ia.md): tarefa, prompt, resultado, ajuste humano e erros da IA. O modelo semântico foi alterado pelo Claude por meio do servidor MCP de modelagem do Power BI, e as páginas do relatório são arquivos PBIR gerados por [`scripts/build_report.py`](scripts/build_report.py), revisados por captura de tela no Desktop.

## Dados

- [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (licença CC BY-NC-SA 4.0).
- [API SGS do Banco Central](https://dadosabertos.bcb.gov.br/) para IPCA e câmbio.
