# Olist on Azure with Power BI

An end-to-end Azure data pipeline on the public Olist e-commerce dataset: files land in Data Lake Gen2, Azure Data Factory loads Azure SQL (`stg`, `core`, `gold`), a Power BI star-schema model and three-page report sit on top, and an AI-generated analysis text is refreshed with every load.

## Business problem

How did revenue, delivery time and customer satisfaction evolve at Olist between 2016 and 2018, in nominal terms and adjusted for inflation (IPCA)?

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/architecture-dark.png">
  <img alt="Architecture: Olist files and the BCB SGS API land in Data Lake Gen2, Data Factory loads Azure SQL, and Power BI reads the gold layer" src="docs/img/architecture.png">
</picture>

| Layer | Service | Why |
|---|---|---|
| Ingestion and orchestration | Azure Data Factory | Managed pipelines, pay per run |
| Landing | Azure Data Lake Storage Gen2 | Low-cost storage with a folder hierarchy |
| Transformation | Azure SQL Database (free offer), schemas `stg`, `core`, `gold` | Small volume, SQL is enough, no cost within the monthly limit |
| Secrets | Azure Key Vault | No password in code or in the pipeline |
| Semantic model and report | Power BI Desktop, PBIP format (TMDL and PBIR) | Versionable in Git |
| AI in development | Claude + Power BI Modeling MCP | Creates measures, relationships and descriptions directly in the model |
| AI in the report | Gemini, called by Data Factory | Analysis text rebuilt on every load |

A single pipeline, `pl_orchestrate_load`, runs the whole load: Olist files and Central Bank series into `stg`, the `core` and `gold` procedures, then the AI text generation.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/orchestration-pipeline-dark.png">
  <img alt="Pipeline orchestration" src="docs/img/orchestration-pipeline.png">
</picture>

The model is a star schema with four fact tables and five dimensions, plus a monthly indicators table (IPCA and USD/BRL).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/model-relationships-dark.png">
  <img alt="Semantic model relationships" src="docs/img/model-relationships.png">
</picture>

Each component, the data flow and the authentication between services are described in [`docs/arquitetura.md`](docs/arquitetura.md). Decisions and alternatives are in [`docs/adr/`](docs/adr/) and costs in [`docs/custos.md`](docs/custos.md). The documentation under `docs/` is written in Portuguese.

## The report

Three pages with button navigation, synchronized year and month filters and a title that changes with the data. Year-over-year comparisons always use the same months, because the dataset ends in August 2018.

### Executive Overview

![Executive Overview page](img/executive-overview.png)

From January to August 2018 revenue was R$ 7.39 million, 137% above the same period of 2017, while the late delivery rate rose from 3.5% to 7.7%.

### Sales

![Sales page](img/sales.png)

Nominal and real revenue side by side (adjusted by IPCA to December 2018 prices), with a selector that switches the chart basis. São Paulo concentrates 40.3% of revenue.

### Delivery & Satisfaction

![Delivery & Satisfaction page](img/delivery-satisfaction.png)

Orders delivered on time average a review score of 4.30; late orders average 2.24. The score drops with each delay band, and the North and Northeast states have the longest delivery times.

### AI-generated text

The "AI insight" strip on each page is written by a language model (Gemini, free-tier key) at the end of every load. The database computes the aggregated indicators, Data Factory sends only those figures to the model, with the key read from Key Vault through the managed identity, and stores the answer in `gold.ai_insights`. When the reader applies a filter, the strip switches to a rule-based DAX text that follows the selection. Details in [`docs/setup-relatorio-r08.md`](docs/setup-relatorio-r08.md).

## Access control

Row-level security is defined in the semantic model (`powerbi/OlistAnalytics.SemanticModel/definition/roles/`) and was tested in Power BI Desktop and in the Power BI Service.

| Role | Type | What the user sees |
|---|---|---|
| All Data | No filter | Every region, plus the AI-generated text |
| Regional Manager | Dynamic: `USERPRINCIPALNAME()` matched against `gold.user_region_access` | Only the customer regions mapped to the signed-in user; a user with no mapping sees no rows |
| Southeast Region | Static filter on `Geography[Region]` | Only Southeast customers |

![Regional Manager role, signed in as a South manager: revenue and the region chart show South only](img/rls-manager-south.png)

In the Service, a viewer who belongs to no role gets "Access denied" even with workspace access.

![Power BI Service message for a viewer outside every role](img/service-no-role-access-denied.png)

The full walkthrough and the test results are in [`docs/setup-seguranca-acesso.md`](docs/setup-seguranca-acesso.md) (written in Portuguese).

## Repository layout

```
.
├── infra/          Infrastructure as code (Bicep) and Azure configuration notes
├── pipelines/      Azure Data Factory definitions (root folder of the ADF Git integration)
├── sql/            Azure SQL scripts: 00_setup, stg, core, gold, quality and migrations
├── powerbi/        Power BI project (PBIP: .Report in PBIR, .SemanticModel in TMDL) and themes
├── docs/           Decisions (ADR), costs, AI log and setup guides (Portuguese)
├── data/           Local samples (ignored by Git)
├── img/            Screenshots of the process and the report
├── scripts/        Local utilities (e.g. the report page generator)
└── .claude/        Claude Code configuration (third-party skills are kept out of Git)
```

## Run it

Each step has a walkthrough in [`docs/`](docs/), written for the Azure portal.

1. Azure and tooling: `setup-azure-f02.md`, `setup-azure-f03.md`, `setup-mcp-f04.md`.
2. Ingestion: `setup-ingestao-a01.md`, `setup-ingestao-a03.md`, `setup-ingestao-a05.md`.
3. Transformation and orchestration: `setup-transformacao-t01.md`, `setup-transformacao-gold.md`, `setup-orquestracao-t06.md`. The scripts in `sql/` run in numeric order, and the checks in `sql/quality/` must return zero difference.
4. AI layer: `setup-relatorio-r08.md` (Key Vault, model key and pipeline).
5. Open `powerbi/OlistAnalytics.pbip` in Power BI Desktop, enter the server name and refresh the data.

## AI usage

Every relevant use of Claude is logged in [`docs/diario-ia.md`](docs/diario-ia.md): task, prompt, result, human adjustment and AI mistakes. The semantic model was changed by Claude through the Power BI Modeling MCP server, and the report pages are PBIR files generated by [`scripts/build_report.py`](scripts/build_report.py) and reviewed through screenshots in Desktop.

## Data

- [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (CC BY-NC-SA 4.0).
- [Central Bank of Brazil SGS API](https://dadosabertos.bcb.gov.br/) for IPCA and exchange rate.
