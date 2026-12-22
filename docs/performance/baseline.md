# Performance: linha de base (R-07 e P-01)

Medição de 22/12/2026, no Power BI Desktop, modelo em modo Import, sem papel de RLS ativo.

## Tempo dos visuais (Performance Analyzer)

Arquivo: `perf-baseline.json` (três páginas, atualização de todos os visuais).

| Página | Visuais | Visual mais demorado, do clique ao desenho | Soma do tempo de DAX |
|---|---|---|---|
| Executive Overview | 35 | 440 ms | 265 ms |
| Sales | 33 | 516 a 741 ms | 213 a 345 ms |
| Delivery & Satisfaction | 33 | 733 a 925 ms | 460 a 795 ms |

Nenhum visual passa de 1 segundo, que é o critério da R-07. O tempo total de cada visual é quase todo espera na fila: a página dispara mais de 30 consultas juntas e cada consulta, sozinha, leva de 14 a 40 ms.

A exceção é o gráfico **Review score by delivery delay**, com 163 a 354 ms de DAX. A medida `Review Score by Delivery` leva os pedidos de `Orders` para `Reviews` com `TREATAS` sobre `order_id`, um texto de 32 caracteres com 99 mil valores distintos.

## Tamanho do modelo (VertiPaq Analyzer, DAX Studio)

Cerca de 66 MB no total.

| Tabela | Linhas | Tamanho |
|---|---|---|
| Reviews | 99.224 | 15,9 MB |
| Order Items | 112.650 | 12,3 MB |
| Orders | 99.441 | 11,5 MB |
| Payments | 103.886 | 10,6 MB |
| Customer | 96.096 | 10,1 MB |
| Product | 32.951 | 3,0 MB |
| Geography | 19.177 | 2,1 MB |
| Seller, Date, AI Insights e demais | | 0,7 MB |

Colunas com os maiores dicionários (consulta `INFO.STORAGETABLECOLUMNS()` pelo servidor MCP):

| Coluna | Dicionário | Usada em medida ou relação? |
|---|---|---|
| `Orders[order_id]` | 4,4 MB | Sim, `Review Score by Delivery` |
| `Reviews[order_id]` | 4,4 MB | Sim, `Review Score by Delivery` |
| `Order Items[order_id]` | 4,4 MB | Sim, `Average Order Value` |
| `Payments[order_id]` | 4,4 MB | Não |
| `Reviews[review_id]` | 4,4 MB | Não |
| `Customer[customer_unique_id]` | 4,3 MB | Não |
| `customer_key` (5 tabelas) | 2,4 MB cada | Sim, relação |
| `Product[product_id]` | 1,3 MB | Não |
| `Seller[seller_id]` | 0,1 MB | Não |

Os identificadores em texto respondem por cerca de 28 MB, mais de 40% do modelo.

## Proposta para a P-02 e a P-03

1. **Remover do modelo as cinco colunas de texto sem uso** (`Payments[order_id]`, `Reviews[review_id]`, `Customer[customer_unique_id]`, `Product[product_id]`, `Seller[seller_id]`). Ganho estimado: 14,5 MB, perto de 22% do modelo. Elas continuam no banco.
2. **Trocar `order_id` em texto por uma chave inteira `order_key`** criada na camada gold, nas tabelas Orders, Order Items e Reviews. Ganho estimado: mais 10 MB ou mais, e o `TREATAS` do gráfico mais lento passa a comparar inteiros.
3. Medir de novo com os mesmos passos e registrar o antes e depois, incluindo uma rodada com o papel `Regional Manager` ativo (parte que falta da S-07).

Pendente: o arquivo `model-baseline.vpax` não estava na pasta na hora desta análise. Os tamanhos por tabela vieram da tela do DAX Studio e os dicionários, de consulta direta ao modelo.
