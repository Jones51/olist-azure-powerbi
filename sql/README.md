# sql

Azure SQL Database scripts, run in numeric order. Every script can be run again safely.

| Folder | Content |
|---|---|
| `00_setup/` | Schemas, users and permissions |
| `stg/` | Staging tables, one per source file, with `_load_date` and `_source_file` |
| `core/` | Typed, cleaned and deduplicated tables, loaded by `core.usp_load_all` (T-01) |
| `gold/` | Star schema: dimensions, facts and monthly indicators, loaded by `gold.usp_load_all` (T-03 to T-05) |
| `quality/` | Checks that compare each layer with the expected numbers (`900_check_stg`, `910_check_core`, `920_check_gold`) |
| `migrations/` | One-off scripts that change objects already deployed |

File names follow `NNN_description.sql`, for example `gold/300_gold_tables.sql`. Object names follow [docs/naming-conventions.md](../docs/naming-conventions.md).
