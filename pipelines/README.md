# pipelines

Azure Data Factory definitions for `adf-olist-dev-01`.

The factory runs in live mode, so the JSON files in `adf/` are a reference copy written by hand from the setup guides, not an export. If Git integration is turned on later, `adf/` is the root folder (Manage > Git configuration > Root folder: `/pipelines/adf`) and Data Factory will keep these files itself.

| Pipeline | Story | What it does |
|---|---|---|
| `pl_ingest_bcb_sgs` | A-03 | Calls the Banco Central SGS API (IPCA and US dollar) and writes JSON to `landing/bcb/<series>/load_date=YYYY-MM-DD/` |
| `pl_load_stg_olist` | A-05 | Copies the 9 Olist CSV files from the lake into the `stg.olist_*` tables |
| `pl_load_stg_bcb` | A-05 | Copies the SGS JSON files from the lake into `stg.bcb_sgs` |
| `pl_orchestrate_load` | T-06 | Runs the two stg loads, then `core.usp_load_all` and `gold.usp_load_all` |

The Olist CSV files are uploaded by hand to `landing/olist/load_date=YYYY-MM-DD/` (A-02). Names follow [docs/naming-conventions.md](../docs/naming-conventions.md).

Cost tip: keep triggers off during development and run by hand. Each copy activity is billed for at least 1 minute of DIU.
