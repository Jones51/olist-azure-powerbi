# pipelines

Definições do Azure Data Factory.

A pasta `adf/` será a **pasta raiz** da integração Git do Data Factory (Manage > Git configuration > Root folder: `/pipelines/adf`). Ao conectar, o ADF cria aqui as subpastas `pipeline/`, `dataset/`, `linkedService/` e `trigger/` com um JSON por objeto.

| Pipeline | História | O que faz |
|---|---|---|
| `pl_ingest_olist` | A-02 | Copia os 9 CSVs da Olist para `landing/olist/load_date=AAAA-MM-DD/` |
| `pl_ingest_bcb_sgs` | A-03, A-04 | Consulta a API SGS (IPCA e dólar) e grava JSON em `landing/bcb/<série>/load_date=AAAA-MM-DD/` |
| `pl_load_stg` | A-05 | Copia os arquivos do ADLS para as tabelas `stg` do Azure SQL |
| `pl_transform` | T-06 | Chama as procedures de `core` e `gold` em ordem |
| `pl_main` | T-06 | Orquestra tudo numa execução |

Dica de custo: deixe os gatilhos desativados durante o desenvolvimento e rode manualmente. Cada atividade de cópia cobra no mínimo 1 minuto de DIU.
