# Naming conventions

This project is an international portfolio piece, so every technical name is in English: Azure Data Factory objects, database objects, data lake folders, file names and the values the report shows. The standard was adopted on 2026-12-18, and objects created earlier with Portuguese names were renamed (see [Renamed objects](#renamed-objects)).

## General rules

- English, lowercase, words separated by underscores (`snake_case`).
- No accents, no spaces, no abbreviations that are not obvious.
- Names from a data source are kept exactly as the source delivers them in the `stg` layer, including spelling mistakes. They are fixed from `core` onwards.
- Proper names stay as they are: `olist`, `bcb` (Banco Central do Brasil), `sgs` (its time series system), `ipca` (the Brazilian consumer price index) and `boleto` (a Brazilian payment method).

## Azure resources

`<type>-olist-<environment>[-<nn>]`, for example `rg-olist-dev`, `adf-olist-dev-01`, `sql-olist-dev-01`. Storage accounts cannot have hyphens: `stolistdev0001`. These names were already in English and did not change.

## Data lake

`landing/<source>/[<series>/]load_date=YYYY-MM-DD/<file>`

| Path | Content |
|---|---|
| `landing/olist/load_date=.../` | The 9 Olist CSV files, unchanged |
| `landing/bcb/sgs_433_ipca/load_date=.../sgs_433.json` | IPCA, monthly |
| `landing/bcb/sgs_1_usd/load_date=.../sgs_1.json` | US dollar selling rate, daily |

## Azure Data Factory

| Object | Pattern | Examples |
|---|---|---|
| Linked service | `ls_<technology>_<target>` | `ls_adls_olist`, `ls_sqldb_olist`, `ls_http_bcb` |
| Dataset | `ds_<technology>_<area>_<content>` | `ds_adls_landing_csv`, `ds_sql_stg_table` |
| Pipeline | `pl_<verb>_<target>` | `pl_ingest_bcb_sgs`, `pl_load_stg_olist`, `pl_orchestrate_load` |
| Activity | `<Verb>_<object>`, first letter uppercase | `Copy_csv_to_stg`, `ForEach_file`, `Load_core` |
| Parameter | `snake_case` noun | `load_date`, `files`, `series`, `folder`, `file`, `table` |

Pipeline verbs: `ingest` brings data from outside into the lake, `load` moves data between layers, `orchestrate` only calls other pipelines and procedures.

## Database

| Object | Pattern | Examples |
|---|---|---|
| Schema | layer name | `stg`, `core`, `gold` |
| `stg` table | `<source>_<file>` | `stg.olist_orders`, `stg.bcb_sgs` |
| `core` table | source entity, plural | `core.orders`, `core.order_items` |
| Dimension | `dim_<entity>`, singular | `gold.dim_customer`, `gold.dim_date` |
| Fact | `fact_<event>`, plural | `gold.fact_order_items`, `gold.fact_payments` |
| Procedure | `usp_<verb>_<object>` | `core.usp_load_orders`, `gold.usp_load_all` |
| Function | `fn_<what_it_returns>` | `gold.fn_region` |
| View | `vw_<content>` | `gold.vw_order_keys` |
| Technical column | leading underscore | `_source_file`, `_load_date` |

Column suffixes:

| Suffix | Meaning | Example |
|---|---|---|
| `_key` | Surrogate integer key, used only for relationships | `customer_key` |
| `_id` | Identifier that comes from the source | `order_id` |
| `_at` | Date and time | `order_purchase_at` |
| `_date` | Date only | `estimated_delivery_date` |
| `_amount` | Money, in BRL | `product_amount` |
| `_count` | Whole-number quantity | `order_count` |
| `_pct` | Percentage | `ipca_monthly_pct` |
| `is_` / `has_` (prefix) | Yes or no | `is_late`, `has_comment` |

## Files in the repository

| Folder | Pattern | Examples |
|---|---|---|
| `sql/<layer>/` | `NNN_<content>.sql`, numbered in run order | `200_core_tables.sql`, `310_gold_procedures.sql` |
| `sql/quality/` | `9NN_check_<layer>.sql` | `920_check_gold.sql` |
| `sql/migrations/` | `NNN_<what_changes>.sql`, one-off scripts | `001_rename_to_english.sql` |
| `pipelines/adf/` | one JSON per object, named after it | `pipeline/pl_load_stg_olist.json` |
| `docs/img/` | `<subject>.<ext>` | `gold-star-schema.png` |

SQL comments and commit messages for code are written in English. The step-by-step guides in `docs/` are in Portuguese for now.

## Renamed objects

### Azure Data Factory

| Before | After |
|---|---|
| `ds_adls_landing_binario` | `ds_adls_landing_binary` |
| `ds_sql_stg_tabela` | `ds_sql_stg_table` |
| dataset parameters `pasta`, `arquivo`, `tabela` | `folder`, `file`, `table` |
| `pl_ingest_bcb_sgs` parameters `serie_codigo`, `serie_pasta`, `data_inicial`, `data_final` | `series_code`, `series_folder`, `start_date`, `end_date` |
| `Copy_sgs_para_landing` | `Copy_sgs_to_landing` |
| `pl_load_stg_olist` parameter `arquivos`, item keys `arquivo`, `tabela` | `files`, item keys `file`, `table` |
| `ForEach_arquivo`, `Copy_csv_para_stg` | `ForEach_file`, `Copy_csv_to_stg` |
| `pl_load_stg_bcb` item keys `codigo`, `pasta` | `code`, `folder` |
| `Limpa_stg_bcb`, `ForEach_serie`, `Copy_json_para_stg` | `Truncate_stg_bcb`, `ForEach_series`, `Copy_json_to_stg` |
| data lake folder `bcb/sgs_1_dolar` | `bcb/sgs_1_usd` |

### Database

| Before | After |
|---|---|
| `stg.bcb_sgs.serie_codigo` | `series_code` |
| `core.bcb_sgs` (`serie_codigo`, `data_referencia`, `valor`) | (`series_code`, `reference_date`, `series_value`) |
| `core.carga_log` | `core.load_log` |
| `core.usp_carrega_*`, `core.usp_carrega_tudo`, `core.usp_registra_carga` | `core.usp_load_*`, `core.usp_load_all`, `core.usp_log_load` |
| `gold.dim_data`, `dim_cliente`, `dim_produto`, `dim_vendedor`, `dim_geografia` | `gold.dim_date`, `dim_customer`, `dim_product`, `dim_seller`, `dim_geography` |
| `gold.fato_pedidos`, `fato_itens_pedido`, `fato_pagamentos`, `fato_avaliacoes` | `gold.fact_orders`, `fact_order_items`, `fact_payments`, `fact_reviews` |
| `gold.indicadores_mensais` | `gold.monthly_indicators` |
| `gold.usp_carrega_*`, `gold.fn_regiao`, `gold.vw_pedido_chaves` | `gold.usp_load_*`, `gold.fn_region`, `gold.vw_order_keys` |

### Files

| Before | After |
|---|---|
| `sql/00_setup/002_usuario_adf.sql`, `003_permissao_adf_stg.sql`, `004_permissao_adf_procedimentos.sql` | `002_adf_user.sql`, `003_adf_stg_permission.sql`, `004_adf_procedure_permission.sql` |
| `sql/core/200_core_tabelas.sql`, `210_core_procedimentos.sql` | `200_core_tables.sql`, `210_core_procedures.sql` |
| `sql/gold/300_gold_tabelas.sql`, `310_gold_procedimentos.sql` | `300_gold_tables.sql`, `310_gold_procedures.sql` |
| `sql/quality/900_confere_stg.sql`, `910_confere_core.sql`, `920_confere_gold.sql` | `900_check_stg.sql`, `910_check_core.sql`, `920_check_gold.sql` |
| `docs/img/modelo-estrela-gold.*`, `pipeline-orquestracao.*` | `gold-star-schema.*`, `orchestration-pipeline.*` |

## Not renamed yet

- The proof-of-concept objects from story F-05: in Data Factory `pl_poc_csv_to_sql`, `ds_adls_poc_pedidos` and `ds_sql_stg_poc_pedidos`, the table `stg.poc_pedidos`, its script `sql/stg/100_stg_poc_pedidos.sql` and the file `landing/poc/poc_pedidos.csv`. They are no longer used and are candidates for removal.
- The guides in `docs/` and the helper scripts in `scripts/` keep their Portuguese file names until the documentation language is decided.
