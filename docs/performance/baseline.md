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

Os itens 2 e 3 foram aplicados em seguida; ver "Resultado final".

Como interpretar estas medições à mão: [como-interpretar.md](como-interpretar.md).

### Tempo dos visuais depois dos cortes (23/12/2026)

Arquivo: `perf-after-cuts.json`, mesmos passos da linha de base.

| Página | Soma do tempo de DAX, antes | Depois |
|---|---|---|
| Executive Overview | 265 ms | 624 ms |
| Sales | 213 a 345 ms | 216 a 282 ms |
| Delivery & Satisfaction | 460 a 795 ms | 483 a 786 ms |

O tempo de consulta ficou no mesmo patamar, como esperado: remover colunas sem uso reduz memória, não o tempo das consultas que não as liam. A Overview variou para cima nesta rodada e o maior visual passou de 1 segundo na troca de página (1,1 s na Sales e 1,3 s na Delivery), com o mesmo tempo de DAX. É variação entre execuções, dominada pela fila, e pede repetição com cache limpo antes de qualquer conclusão.

## Resultado final (23/12/2026)

Arquivo: `model-after-order-key.vpax`. Aplicados os itens 1 a 3 da proposta, com `order_key` inteiro criado na camada gold (`sql/migrations/003_add_order_key.sql`).

| Tabela | Antes | Depois |
|---|---|---|
| Reviews | 15,2 MB | 1,4 MB |
| Order Items | 11,7 MB | 3,2 MB |
| Orders | 11,0 MB | 3,4 MB |
| Payments | 10,1 MB | 2,3 MB |
| Customer | 9,6 MB | 3,7 MB |
| Product | 2,8 MB | 1,0 MB |
| Geography | 2,0 MB | 1,8 MB |
| **Modelo** | **63,3 MB** | **17,4 MB** |

Redução de 72%. O que mais contou foi a codificação por valor nas chaves inteiras das tabelas de fatos: `customer_key` caiu de 3,4 MB para 0,3 MB em cada fato, e o `order_key` ocupa 0,3 MB onde o `order_id` ocupava 5,3 MB. No lado das dimensões a chave continua em dicionário (HASH), porque a coluna do lado "um" de uma relação precisa dele. Por isso `Customer[customer_key]`, com 2,7 MB, passou a ser a maior coluna do modelo.

Consulta do gráfico "Review score by delivery delay" (nota e participação por faixa de atraso em 2018), com cache limpo:

| Situação | Tempo |
|---|---|
| Linha de base, no Performance Analyzer | 163 a 354 ms |
| Depois, sem papel de RLS | 60 ms (36 ms de storage engine, 24 ms de formula engine) |
| Depois, com o papel `Southeast Region` | 80 ms |

A medição "depois" foi feita por consulta equivalente pelo servidor MCP, não pelo Performance Analyzer, então a comparação com a linha de base é aproximada. A diferença com e sem RLS, de 20 ms, fecha a parte de performance da S-07.

Medidas conferidas depois da troca, idênticas à linha de base: receita 13.591.643,70, ticket médio 137,75, 99.441 pedidos, nota média 4,086, nota no prazo 4,29 e com atraso 2,27, pagamentos 16.008.872,12. Com o papel `Southeast Region`, 2018 segue em 4.894.010,58 e 37.684 pedidos.
