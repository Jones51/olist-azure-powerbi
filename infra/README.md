# infra

Infraestrutura do Azure.

- `bicep/`: definição em Bicep de storage, Data Factory, Key Vault e Azure SQL (história A-07, P3). Até lá, os recursos são criados pelo portal seguindo [`../docs/setup-azure-f02.md`](../docs/setup-azure-f02.md).

## Convenção de nomes

| Recurso | Padrão | Exemplo |
|---|---|---|
| Grupo de recursos | `rg-<projeto>-<ambiente>` | `rg-olist-dev` |
| Storage (ADLS Gen2) | `st<projeto><ambiente><sufixo>` (só minúsculas e números, até 24) | `stolistdev01` |
| Data Factory | `adf-<projeto>-<ambiente>-<sufixo>` | `adf-olist-dev-01` |
| Servidor SQL | `sql-<projeto>-<ambiente>-<sufixo>` | `sql-olist-dev-01` |
| Banco SQL | `sqldb-<projeto>` | `sqldb-olist` |
| Key Vault | `kv-<projeto>-<ambiente>-<sufixo>` | `kv-olist-dev-01` |

## Tags aplicadas em todos os recursos

| Tag | Valor |
|---|---|
| `projeto` | `olist-portfolio` |
| `ambiente` | `dev` |
| `dono` | `joao` |
| `custo` | `free-tier` |
