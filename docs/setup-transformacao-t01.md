# T-01: camada core (tipar, limpar e deduplicar)

Objetivo: transformar as tabelas `stg`, que guardam tudo como texto, em tabelas `core` com tipos corretos, chave primária e regras de limpeza documentadas. É a primeira história do épico de transformação e roda inteira dentro do Azure SQL Database, sem recurso novo no Azure.

**Custo:** nenhum recurso novo. A carga usa alguns segundos de vCore da cota gratuita do banco (100.000 por mês).

**Tempo estimado:** 15 minutos.

**Aviso:** os scripts foram escritos pelo Claude e os números esperados foram calculados direto nos 9 arquivos CSV, mas o SQL não foi executado pelo Claude no seu banco. A conferência do passo 3 é o que valida.

## O que muda de `stg` para `core`

| `stg` | `core` |
|---|---|
| Tudo `NVARCHAR` | Datas, inteiros e decimais de verdade |
| Sem chave | Chave primária em toda tabela |
| Nomes iguais ao CSV | Nomes corrigidos (lista abaixo) |
| 1.000.163 pontos de geolocalização | 19.015 linhas, uma por prefixo de CEP |
| 71 categorias traduzidas | 73, com as 2 que faltavam na fonte |

A carga é feita por procedimentos armazenados, um por tabela, mais o `core.usp_load_all`, que chama todos. Na história T-06, o Data Factory vai chamar esse procedimento logo depois da cópia para a `stg`.

## Regras de limpeza

Valem para todas as tabelas:

1. Texto passa por `TRIM`, e texto vazio vira `NULL`.
2. Conversões usam `TRY_CONVERT`. Valor inválido em coluna opcional vira `NULL`. Em coluna obrigatória, a carga falha em vez de gravar dado errado.
3. Linha sem chave é descartada.
4. Chave repetida fica com uma linha só, a de `_load_date` mais recente. Hoje não há repetição, mas a regra protege contra uma carga em dobro.
5. Cada tabela é apagada e recarregada dentro de uma transação. Se algo falhar, ela fica como estava.

Regras específicas:

| Tabela | Chave | Regra |
|---|---|---|
| `core.customers` | `customer_id` | Prefixo de CEP com 5 dígitos, cidade em minúsculas, UF em maiúsculas. Lembrete: há 99.441 linhas, mas 96.096 clientes únicos (`customer_unique_id`). |
| `core.sellers` | `seller_id` | Mesmas regras de CEP, cidade e UF. |
| `core.geolocation` | `zip_code_prefix` | Uma linha por prefixo. Coordenada é a média dos pontos dentro do território brasileiro (latitude entre -33,75 e 5,27, longitude entre -73,99 e -34,79). 42 pontos da fonte caem fora disso e são ignorados. 5 prefixos só têm pontos fora e ficam com coordenada `NULL`. Cidade e UF são a combinação mais frequente do prefixo. |
| `core.category_translation` | `product_category_name` | Inclui `pc_gamer` e `portateis_cozinha_e_preparadores_de_alimentos`, usadas por 13 produtos e ausentes da tradução original. Ficam marcadas com `is_manual = 1`. |
| `core.products` | `product_id` | 610 produtos sem categoria ficam com `NULL`. O rótulo "sem categoria" é decisão da camada `gold`. |
| `core.orders` | `order_id` | Datas convertidas. Pedidos sem aprovação (160) ou sem entrega (2.965) ficam com `NULL` nessas datas, o que é esperado para pedidos cancelados ou em andamento. |
| `core.order_items` | `order_id` + `order_item_id` | Preço e frete em `DECIMAL(10,2)`. |
| `core.order_payments` | `order_id` + `payment_sequential` | Valor em `DECIMAL(10,2)`. |
| `core.order_reviews` | `review_id` + `order_id` | `review_id` sozinho se repete (98.410 distintos em 99.224 linhas), por isso a chave é o par. |
| `core.bcb_sgs` | `series_code` + `reference_date` | Data convertida de `DD/MM/AAAA`. Série 433 é o IPCA mensal em %, série 1 é o dólar de venda diário em R$. |

Nomes corrigidos em relação à fonte:

| Fonte | `core` |
|---|---|
| `product_name_lenght` | `product_name_length` |
| `product_description_lenght` | `product_description_length` |
| `order_purchase_timestamp` | `order_purchase_at` |
| `order_delivered_carrier_date` | `order_delivered_carrier_at` |
| `order_delivered_customer_date` | `order_delivered_customer_at` |
| `shipping_limit_date` | `shipping_limit_at` |
| `review_creation_date` | `review_created_date` |
| `review_answer_timestamp` | `review_answered_at` |
| `data` (Banco Central) | `reference_date` |
| `valor` (Banco Central) | `series_value` |

A convenção é: coluna com data e hora termina em `_at`, coluna só com data termina em `_date`.

**Estas regras são a parte que cabe a você validar.** Se discordar de alguma, por exemplo preferir a mediana na geolocalização ou manter os nomes originais, me diga antes de seguir para a `gold`.

## Passo 1. Criar as tabelas e os procedimentos

No VS Code, conectado ao banco **`sqldb-olist`** (confira no rodapé que não é o `master`), execute nesta ordem:

1. `sql\core\200_core_tables.sql`
2. `sql\core\210_core_procedures.sql`

Os dois devem terminar com "Commands completed successfully".

## Passo 2. Carregar

Em uma nova consulta, execute:

```sql
EXEC core.usp_load_all;
```

Deve levar menos de um minuto. Se o banco estiver pausado, a primeira tentativa pode demorar ou falhar por tempo esgotado. Nesse caso, espere um minuto e rode de novo.

O resultado é um resumo com 10 linhas. O esperado:

| table_name | stg_rows | core_rows |
|---|---:|---:|
| customers | 99.441 | 99.441 |
| sellers | 3.095 | 3.095 |
| geolocation | 1.000.163 | 19.015 |
| category_translation | 71 | 73 |
| products | 32.951 | 32.951 |
| orders | 99.441 | 99.441 |
| order_items | 112.650 | 112.650 |
| order_payments | 103.886 | 103.886 |
| order_reviews | 99.224 | 99.224 |
| bcb_sgs | 786 | 786 |

Só `geolocation` e `category_translation` têm diferença, e as duas são intencionais.

## Passo 3. Conferir

Execute `sql\quality\910_check_core.sql`. Ele devolve três resultados:

1. Uma lista de verificações com `esperado`, `obtido` e `difference`. **A coluna `difference` deve estar toda zerada.** Ela cobre contagem de linhas, somas em dinheiro (preço R$ 13.591.643,70, frete R$ 2.251.909,54, pagamentos R$ 16.008.872,12), regras de limpeza e integridade entre tabelas.
2. O período dos pedidos: de 04/09/2016 a 17/10/2018.
3. Quatro fatos conhecidos da fonte, que não são erro: 775 pedidos sem itens, 1 pedido sem pagamento, 157 prefixos de CEP de clientes e 7 de vendedores sem geolocalização.

## Passo 4. Fechar

1. Feche a conexão no VS Code, para o banco poder pausar.
2. Guarde um print do resultado da conferência em `img\`.
3. Registre a história em `docs\diario-ia.md`.
4. Rode `git push`.

## Se der erro

| Erro | Causa provável | O que fazer |
|---|---|---|
| `Cannot find the schema 'core'` ou `Invalid object name 'stg...'` | Conexão no banco `master` | Trocar para `sqldb-olist` |
| `String or binary data would be truncated` | Um valor maior que a coluna de destino | Me envie a mensagem completa, que indica a tabela e a coluna |
| `Cannot insert the value NULL into column ...` | Valor obrigatório que não converteu | Me envie a mensagem. A tabela afetada fica como estava, por causa da transação |
| Diferença diferente de zero na conferência | Regra ou dado diferente do previsto | Me envie o print da linha |

## Próximas histórias

- **T-03 a T-05:** camada `gold`, com dimensões, fatos e indicadores econômicos mensais.
- **T-06:** o Data Factory chama `core.usp_load_all` depois da cópia.
- **T-02 (P2):** transformar parte dessa conferência em verificações que interrompem o pipeline.
