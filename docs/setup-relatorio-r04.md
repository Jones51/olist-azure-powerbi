# R-04: faixa de atraso na gold (preparação da página Delivery & Satisfaction)

A página de entrega e satisfação precisa classificar cada pedido por faixa de atraso. A regra fica na camada gold, em duas colunas calculadas e persistidas de `gold.fact_orders`, derivadas de `days_late`:

| `days_late` | `delay_band` | `delay_band_order` |
|---|---|---|
| nulo (sem data de entrega) | Not delivered | 0 |
| até 0 | On time | 1 |
| 1 a 3 | 1 to 3 days late | 2 |
| 4 a 7 | 4 to 7 days late | 3 |
| mais de 7 | More than 7 days late | 4 |

Como as colunas são calculadas, o procedimento `gold.usp_load_fact_orders` não muda e não é preciso recarregar os dados.

## Passo a passo

1. No VS Code (extensão MSSQL, conectado ao `sqldb-olist`), abra e execute `sql/migrations/002_add_delay_band.sql`. O script pode ser executado mais de uma vez.
2. Confira o resultado do próprio script: cinco linhas, e as três faixas de atraso (ordem 2, 3 e 4) somam 6.535 pedidos. "Not delivered" deve ter 2.965.
3. Execute `sql/quality/920_check_gold.sql`. A coluna `difference` deve continuar zerada, incluindo as duas linhas novas das faixas.
4. Abra `powerbi/OlistAnalytics.pbip`. O modelo já tem as colunas `Orders[Delay Band]` e `Orders[Delay Band Order]` (oculta, usada para ordenar). Atualize a tabela `Orders` (botão direito na tabela, Atualizar dados) ou use Atualizar na guia Página Inicial.
5. Deixe o Desktop aberto para a validação por DAX e a criação das medidas da página.

## Arquivos alterados

- `sql/migrations/002_add_delay_band.sql`: migração para o banco que já existe.
- `sql/gold/300_gold_tables.sql`: a criação da tabela passa a incluir as duas colunas (para uma reconstrução do zero).
- `sql/quality/920_check_gold.sql`: duas conferências novas.
- `powerbi/.../tables/Orders.tmdl`: colunas `Delay Band` e `Delay Band Order`.

O banco pode estar pausado: a primeira conexão pode levar cerca de um minuto.
