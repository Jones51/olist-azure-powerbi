# sql

Scripts do Azure SQL Database, executados em ordem numérica. Todos devem ser reexecutáveis.

| Pasta | Conteúdo |
|---|---|
| `00_setup/` | Schemas, usuários e permissões |
| `stg/` | Tabelas de staging, uma por arquivo de origem, com `_load_date` e `_source_file` |
| `core/` | Procedures que tipam, limpam e deduplicam (T-01) |
| `gold/` | Dimensões, fatos e indicadores econômicos do modelo estrela (T-03 a T-05) |
| `quality/` | Verificações de qualidade que interrompem o pipeline em caso de falha (T-02) |

Padrão de nomes: `NNN_descricao.sql`, por exemplo `gold/310_dim_cliente.sql`.
