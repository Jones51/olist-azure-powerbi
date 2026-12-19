# Olist no Azure + Power BI + Claude

Case de portfólio: pipeline de dados 100% Azure com o dataset público da Olist, modelo semântico e relatório no Power BI Desktop, publicados no Power BI Service, e uso documentado de IA (Claude) no desenvolvimento.

> Status: em construção. A versão final deste README, com capturas de tela e instruções de reprodução, sai na história C-05.

## Andamento

| Épico | Situação |
|---|---|
| Fundação (repositório, Azure, MCP, prova de ponta a ponta) | Concluído |
| Ingestão no Azure | Concluído no essencial (A-01, A-02, A-03, A-05) |
| Transformação no Azure SQL | Concluído no essencial (core, gold e orquestração: T-01, T-03 a T-06) |
| Modelo semântico com Claude via MCP | Prioridade 1 concluída (M-01 a M-04, M-07 e M-08); M-05, M-06 e M-09 em aberto |
| Relatório | A fazer |
| Controle de acesso | A fazer |
| Power BI Service e comparação com Fabric | A fazer |
| Documento do case | A fazer |

## Pergunta de negócio

Como evoluíram receita, prazo de entrega e satisfação dos clientes da Olist entre 2016 e 2018, em valores nominais e corrigidos pela inflação (IPCA)?

## Arquitetura

![Arquitetura da fundação](docs/img/arquitetura-fundacao.png)

O diagrama mostra o estado atual, validado de ponta a ponta com um arquivo de teste. A explicação de cada peça, do fluxo dos dados e de como os serviços se autenticam está em [`docs/arquitetura.md`](docs/arquitetura.md).

| Camada | Serviço | Por quê |
|---|---|---|
| Ingestão e orquestração | Azure Data Factory | Pipelines gerenciados, cobrança por execução |
| Pouso | Azure Data Lake Storage Gen2 | Armazenamento barato com hierarquia de pastas |
| Transformação | Azure SQL Database (oferta gratuita) | Volume pequeno, transformação cabe em SQL, custo zero dentro do limite mensal |
| Segredos | Azure Key Vault | Nenhuma senha no código nem no pipeline |
| Semântica e relatório | Power BI Desktop (gratuito), formato PBIP/TMDL | Versionável no Git |
| Publicação | Power BI Service (teste do Fabric), workspaces Dev e Prod | Atualização agendada, integração Git, pipeline de implantação e RLS imposto |
| IA | Claude + Power BI Modeling MCP | Cria medidas, relacionamentos e descrições direto no modelo |

As decisões e alternativas ficam em [`docs/adr/`](docs/adr/) e os custos em [`docs/custos.md`](docs/custos.md).

## Estrutura do repositório

```
.
├── infra/          Infraestrutura como código (Bicep) e notas de configuração do Azure
├── pipelines/      Definições do Azure Data Factory (pasta raiz da integração Git do ADF)
├── sql/            Scripts do Azure SQL: 00_setup, stg, core, gold e quality
├── powerbi/        Projeto Power BI (PBIP: .Report e .SemanticModel em TMDL) e temas
├── docs/           Decisões (ADR), custos, diário de IA e guias de configuração
├── data/           Amostras locais (ignorada pelo Git)
├── img/            Capturas de tela do processo
├── scripts/        Utilitários locais (ex.: instalar as skills do Claude)
└── .claude/        Configuração do Claude Code (skills de terceiros ficam fora do Git)
```

## Como reproduzir (provisório)

1. Configurar o Azure seguindo os guias de [`docs/`](docs/), na ordem: `setup-azure-f02.md`, `setup-azure-f03.md`, `setup-mcp-f04.md`, `setup-poc-f05.md` e `setup-ingestao-a01.md`.
2. Rodar os scripts de `sql/` na ordem numérica.
3. Executar os pipelines do Data Factory.
4. Abrir `powerbi/*.pbip` no Power BI Desktop e atualizar os dados.

## Uso de IA

Todo uso relevante do Claude é registrado em [`docs/diario-ia.md`](docs/diario-ia.md): tarefa, prompt, resultado, ajuste humano e tempo poupado. O balanço final mostra onde a IA ajudou e onde errou.

## Dados

- [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (licença CC BY-NC-SA 4.0).
- [API SGS do Banco Central](https://dadosabertos.bcb.gov.br/) para IPCA e câmbio.
