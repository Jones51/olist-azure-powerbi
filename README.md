# Olist no Azure + Power BI + Claude

Case de portfólio: pipeline de dados 100% Azure com o dataset público da Olist, modelo semântico e relatório no Power BI Desktop, e uso documentado de IA (Claude) no desenvolvimento.

> Status: em construção. Este README é a versão inicial (história F-01). A versão final, com diagrama, capturas de tela e instruções de reprodução, sai na história C-05.

## Pergunta de negócio

Como evoluíram receita, prazo de entrega e satisfação dos clientes da Olist entre 2016 e 2018, em valores nominais e corrigidos pela inflação (IPCA)?

## Arquitetura (resumo)

```
Olist (CSV)  ─┐
              ├─> Azure Data Factory ─> ADLS Gen2 (pouso) ─> Azure SQL Database (stg → core → gold) ─> Power BI Desktop (Import)
API SGS/BCB ──┘                                                                                          ▲
                                                                                 Claude (Power BI Modeling MCP) constrói e documenta o modelo
```

| Camada | Serviço | Por quê |
|---|---|---|
| Ingestão e orquestração | Azure Data Factory | Pipelines gerenciados, cobrança por execução |
| Pouso | Azure Data Lake Storage Gen2 | Armazenamento barato com hierarquia de pastas |
| Transformação | Azure SQL Database (oferta gratuita) | Volume pequeno, transformação cabe em SQL, custo zero dentro do limite mensal |
| Segredos | Azure Key Vault | Nenhuma senha no código nem no pipeline |
| Semântica e relatório | Power BI Desktop (gratuito), formato PBIP/TMDL | Versionável no Git |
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
├── scripts/        Utilitários locais (ex.: instalar as skills do Claude)
└── .claude/        Configuração do Claude Code (skills de terceiros ficam fora do Git)
```

## Como reproduzir (provisório)

1. Configurar o Azure conforme [`docs/setup-azure-f02.md`](docs/setup-azure-f02.md).
2. Rodar os scripts de `sql/` na ordem numérica.
3. Executar os pipelines do Data Factory.
4. Abrir `powerbi/*.pbip` no Power BI Desktop e atualizar os dados.

## Uso de IA

Todo uso relevante do Claude é registrado em [`docs/diario-ia.md`](docs/diario-ia.md): tarefa, prompt, resultado, ajuste humano e tempo poupado. O balanço final mostra onde a IA ajudou e onde errou.

## Dados

- [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (licença CC BY-NC-SA 4.0).
- [API SGS do Banco Central](https://dadosabertos.bcb.gov.br/) para IPCA e câmbio.
