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

Arquivo: `model-baseline.vpax`. O modelo ocupa 63,3 MB em memória.

| Tabela | Linhas | Tamanho |
|---|---|---|
| Reviews | 99.224 | 15,2 MB |
| Order Items | 112.650 | 11,7 MB |
| Orders | 99.441 | 11,0 MB |
| Payments | 103.886 | 10,1 MB |
| Customer | 96.096 | 9,6 MB |
| Product | 32.951 | 2,8 MB |
| Geography | 19.177 | 2,0 MB |
| Seller, Date, AI Insights e demais | | 0,8 MB |

As colunas mais pesadas, com dicionário, dados e hierarquia somados:

| Coluna | Tipo | Tamanho | Usada em medida ou relação? |
|---|---|---|---|
| `Payments[order_id]` | Texto | 5,3 MB | Não |
| `Order Items[order_id]` | Texto | 5,3 MB | Sim, `Average Order Value` |
| `Orders[order_id]` | Texto | 5,3 MB | Sim, `Review Score by Delivery` |
| `Reviews[order_id]` | Texto | 5,3 MB | Sim, `Review Score by Delivery` |
| `Reviews[review_id]` | Texto | 5,3 MB | Não |
| `Customer[customer_unique_id]` | Texto | 5,2 MB | Não |
| `customer_key` (5 tabelas) | Inteiro | 3,4 MB cada | Sim, relação |
| `Product[product_id]` | Texto | 1,6 MB | Não |
| `product_key` (2 tabelas) | Inteiro | 1,0 MB cada | Sim, relação |
| `Seller[seller_id]` | Texto | 0,2 MB | Não |

Os identificadores em texto somam cerca de 34 MB, pouco mais da metade do modelo. As chaves inteiras estão com codificação por dicionário (HASH), que para um inteiro quase único gasta mais do que a codificação por valor.

## Proposta para a P-02 e a P-03

1. **Remover do modelo as cinco colunas de texto sem uso** (`Payments[order_id]`, `Reviews[review_id]`, `Customer[customer_unique_id]`, `Product[product_id]`, `Seller[seller_id]`). Ganho estimado: 17,5 MB, perto de 28% do modelo. Elas continuam no banco.
2. **Trocar `order_id` em texto por uma chave inteira `order_key`** criada na camada gold, nas tabelas Orders, Order Items e Reviews. Ganho estimado: cerca de 6 MB com a chave em dicionário, mais se ela ficar em codificação por valor, e o `TREATAS` do gráfico mais lento passa a comparar inteiros.
3. **Ajustar as chaves inteiras ocultas**: pedir codificação por valor e desligar a hierarquia de atributo (`IsAvailableInMDX`), que só serve ao Excel. Ganho a medir.
4. Medir de novo com os mesmos passos e registrar o antes e depois, incluindo uma rodada com o papel `Regional Manager` ativo (parte que falta da S-07).

## Depois dos primeiros cortes (22/12/2026)

Aplicado no modelo:

- Removidas as cinco colunas de texto sem uso, também na consulta de origem (`Table.RemoveColumns`), para que não voltem na atualização.
- Hierarquia de atributo desligada (`IsAvailableInMDX = false`) nas chaves ocultas e nos três `order_id` que continuam em uso.

| Medição | Antes | Depois |
|---|---|---|
| Tamanho do modelo | 63,3 MB | cerca de 40 MB |
| Hierarquias de atributo que restaram | não medido | 1,0 MB |

O valor "depois" foi somado por consulta ao modelo (segmentos mais dicionários) e deve ser confirmado com um novo `.vpax`. As medidas conferidas antes e depois deram o mesmo resultado: receita 13.591.643,70, ticket médio 137,75, 99.441 pedidos, nota média 4,086, nota no prazo 4,29 e com atraso 2,27, receita de 2018 no Southeast 4.894.010,58.

Ainda não aplicado: `order_key` inteiro (item 2) e codificação por valor nas chaves (parte do item 3, que precisa do Desktop fechado e de uma atualização completa).

Como interpretar estas medições à mão: [como-interpretar.md](como-interpretar.md).
