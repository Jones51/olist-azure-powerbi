# T-03, T-04 e T-05: camada gold (modelo estrela)

Objetivo: montar, a partir do `core`, as tabelas que o Power BI vai importar. São três histórias do backlog feitas juntas, porque uma depende da outra: dimensões (T-03), fatos (T-04) e indicadores econômicos mensais (T-05).

**Custo:** nenhum recurso novo. A carga usa alguns segundos de vCore da cota gratuita do banco.

**Tempo estimado:** 15 minutos.

**Aviso:** a versão com nomes em português foi executada e conferida em 17/12/2026. Esta versão, com nomes em inglês, tem a mesma lógica e os mesmos números esperados, mas ainda não foi executada. A conferência do passo 3 é o que valida.

## O modelo

![Star schema of the gold layer: the order items fact at the center, with the date, customer, product, seller and geography dimensions, and the monthly indicators joined to the date](img/gold-star-schema.png)

O diagrama mostra a estrela principal, a de vendas. Ele foi feito com a skill `diagram-design`, no visual padrão dela. A origem editável é [`img/gold-star-schema.html`](img/gold-star-schema.html) e há também a versão vetorial em [`img/gold-star-schema.svg`](img/gold-star-schema.svg).

O modelo completo tem quatro fatos. Para não virar um emaranhado de linhas, as outras três ficam nesta matriz, que mostra quais dimensões cada fato usa:

| Fato | `dim_date` | `dim_customer` | `dim_geography` | `dim_product` | `dim_seller` |
|---|:---:|:---:|:---:|:---:|:---:|
| `fact_order_items` | Sim | Sim | Sim | Sim | Sim |
| `fact_orders` | Sim | Sim | Sim | | |
| `fact_payments` | Sim | Sim | Sim | | |
| `fact_reviews` | Sim | Sim | Sim | | |

Em todas, a data é a da compra e a geografia é a do cliente. A `monthly_indicators` não liga em fato nenhum: ela liga na `dim_date` pelo mês (`year_month`).

| Tabela | Uma linha por | Linhas |
|---|---|---:|
| `gold.dim_date` | dia, de 01/01/2016 a 31/12/2018 | 1.096 |
| `gold.dim_customer` | cliente único | 96.096 |
| `gold.dim_product` | produto | 32.951 |
| `gold.dim_seller` | vendedor | 3.095 |
| `gold.dim_geography` | prefixo de CEP | 19.177 |
| `gold.fact_orders` | pedido | 99.441 |
| `gold.fact_order_items` | item de pedido | 112.650 |
| `gold.fact_payments` | pagamento de um pedido | 103.886 |
| `gold.fact_reviews` | avaliação de um pedido | 99.224 |
| `gold.monthly_indicators` | mês, de jan/2016 a dez/2018 | 36 |

Tabelas, colunas e valores estão em inglês, seguindo o padrão do projeto em [`naming-conventions.md`](naming-conventions.md), porque são os nomes que aparecem no Power BI e o portfólio é internacional. As colunas terminadas em `_key` são chaves inteiras, usadas só para os relacionamentos. Elas ficam ocultas no relatório.

## Decisões de desenho

Estas são as escolhas do desenho. Elas foram aceitas na primeira execução da camada, em 17/12/2026, e podem ser revistas.

1. **Cliente é o cliente único, não o cadastro por pedido.** Na fonte, cada pedido gera um `customer_id` novo. A `dim_customer` usa o `customer_unique_id`, que identifica a pessoa. Assim dá para medir recompra: são 96.096 clientes para 99.441 pedidos. O endereço do cliente na dimensão é o do pedido mais recente.
2. **Uma fato a mais do que o backlog pedia: `fact_orders`.** O backlog lista itens, pagamentos e avaliações. Há uma tabela com uma linha por pedido porque prazo de entrega, atraso e status são do pedido, não do item. Colocar isso na tabela de itens faria um pedido com 3 itens contar 3 vezes na média de dias de entrega. Ela também guarda os 775 pedidos sem itens, que sumiriam da contagem.
3. **A geografia dos fatos é a do cliente.** A `dim_geography` liga nos fatos pelo local de entrega. O local do vendedor fica dentro da própria `dim_seller` (cidade, estado, região e coordenada). Isso evita dois relacionamentos entre a mesma dimensão e a mesma fato, que no Power BI obrigam a deixar um inativo.
4. **Data principal é a da compra.** Todas as fatos ligam na `dim_date` por `purchase_date_key`. A `fact_reviews` tem também `review_date_key`, que pode virar um relacionamento inativo mais adiante.
5. **A receita inclui todos os status.** A `fact_order_items` traz `order_status`, e o filtro de cancelados fica para as medidas DAX, onde a regra de negócio fica visível.
6. **Categoria em inglês, com a original ao lado.** A `dim_product` tem `category`, com a tradução que vem da própria Olist, e `category_pt`, com o nome original. Os 610 produtos sem categoria ficam como `no category`. O sublinhado vira espaço: `bed_bath_table` vira `bed bath table`.
7. **Valores descritivos em inglês.** Nomes de mês e de dia da semana, as cinco regiões (`North`, `Northeast`, `Central-West`, `Southeast`, `South`) e os tipos de pagamento (`credit card`, `debit card`, `boleto`, `voucher`, `not defined`). `boleto` fica como está, porque é um meio de pagamento brasileiro sem tradução exata.
8. **Prefixos de CEP sem geolocalização entram na dimensão sem coordenada.** São 162. Eles levam cidade e estado do cadastro do cliente ou do vendedor, e assim nenhum fato fica sem chave.
9. **O texto dos comentários das avaliações não vem para o `gold`.** Fica só a nota e o indicador de que houve comentário. O texto continua no `core`.
10. **Indicadores:** o IPCA vem como variação do mês (`ipca_monthly_pct`) e como índice acumulado com base 100 em dezembro de 2015 (`ipca_index`). O dólar vem como média do mês (`usd_avg`) e como valor do último dia útil (`usd_month_end`).

## Passo 1. Criar as tabelas e os procedimentos

No VS Code, conectado ao banco **`sqldb-olist`**, execute nesta ordem:

1. `sql\gold\300_gold_tables.sql`
2. `sql\gold\310_gold_procedures.sql`

## Passo 2. Carregar

```sql
EXEC gold.usp_load_all;
```

Deve levar menos de um minuto. O resultado lista as 10 tabelas com a quantidade de linhas, que deve bater com a tabela da seção "O modelo".

## Passo 3. Conferir

Execute `sql\quality\920_check_gold.sql`. Ele devolve três resultados:

1. Uma lista de verificações. **A coluna `difference` deve estar toda zerada.** Role até o fim. Ela cobre a quantidade de linhas, a reconciliação de receita, frete e pagamentos com o `core`, os números de entrega e a garantia de que todo fato encontra a sua dimensão.
2. Os indicadores de três meses, para olhar. O índice do IPCA começa em 101,27 e termina em 113,52.
3. A receita por ano, lida do jeito que o Power BI vai ler.

## Passo 4. Fechar

1. Feche a conexão no VS Code, para o banco poder pausar.
2. Guarde um print da conferência em `img\`.
3. Registre as histórias em `docs\diario-ia.md`, incluindo as decisões de desenho que você aceitou ou mudou.
4. Rode `git push`.

## Se der erro

| Erro | Causa provável | O que fazer |
|---|---|---|
| `Invalid object name 'core...'` | Conexão no banco `master`, ou T-01 não executada | Trocar para `sqldb-olist` |
| `Invalid object name 'gold.vw_order_keys'` ou procedimento não encontrado | O script 310 parou no meio | Executar o 310 de novo, inteiro |
| `Cannot insert the value NULL into column ...` | Um fato não encontrou a dimensão | Me envie a mensagem completa |
| Diferença diferente de zero na conferência | Regra ou dado diferente do previsto | Me envie o print da linha |

## Próximas histórias

- **T-06:** o Data Factory chama `core.usp_load_all` e `gold.usp_load_all` depois da cópia, e uma execução atualiza tudo.
- **Épico 4 (M-01 em diante):** conectar o Power BI Desktop ao `gold` e montar o modelo semântico com o Claude via MCP.
- **T-08 (P2):** dicionário de dados das tabelas `gold`.
