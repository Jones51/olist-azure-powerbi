# M-03: medidas base

**Critério de aceite:** cada medida validada por consulta DAX contra a camada gold.

O Claude criou as medidas pelo servidor MCP de modelagem, conectado ao modelo aberto no Power BI Desktop, e validou cada uma com consultas DAX. A parte humana é conferir, salvar o projeto e aceitar a alteração no Git.

## O que foi criado

Uma tabela `Key Measures`, sem dados, que serve só de casa para as medidas (a coluna `Placeholder` fica oculta). Dentro dela, 14 medidas em quatro pastas. Nomes e descrições estão em inglês, e toda medida tem descrição, pasta e formato.

| Pasta | Medida | Fórmula | Formato |
|---|---|---|---|
| Sales | `Revenue` | `SUM ( 'Order Items'[product_amount] )` | R$ |
| Sales | `Freight` | `SUM ( 'Order Items'[freight_amount] )` | R$ |
| Sales | `Freight Ratio` | `DIVIDE ( [Freight], [Revenue] )` | % |
| Sales | `Items Sold` | `COUNTROWS ( 'Order Items' )` | inteiro |
| Sales | `Average Order Value` | `DIVIDE ( [Revenue], DISTINCTCOUNT ( 'Order Items'[order_id] ) )` | R$ |
| Sales | `Payment Amount` | `SUM ( Payments[payment_amount] )` | R$ |
| Orders | `Order Count` | `COUNTROWS ( Orders )` | inteiro |
| Orders | `Customer Count` | `DISTINCTCOUNT ( Orders[customer_key] )` | inteiro |
| Delivery | `Delivered Orders` | `CALCULATE ( COUNTROWS ( Orders ), Orders[Is Delivered] = TRUE () )` | inteiro |
| Delivery | `Average Delivery Days` | `AVERAGE ( Orders[Days to Deliver] )` | 1 casa |
| Delivery | `Late Orders` | `CALCULATE ( COUNTROWS ( Orders ), Orders[Is Late] = TRUE () )` | inteiro |
| Delivery | `Late Delivery Rate` | `DIVIDE ( [Late Orders], [Delivered Orders] )` | % |
| Reviews | `Review Count` | `COUNTROWS ( Reviews )` | inteiro |
| Reviews | `Average Review Score` | `AVERAGE ( Reviews[Review Score] )` | 2 casas |

## Validação

Consulta DAX executada no modelo em 18/12/2026. A coluna "Esperado" traz os números calculados nos arquivos CSV da Olist, os mesmos usados nas conferências `910_check_core.sql` e `920_check_gold.sql`.

| Medida | Resultado | Esperado | Confere |
|---|---|---|---|
| `Revenue` | 13.591.643,70 | 13.591.643,70 | Sim |
| `Freight` | 2.251.909,54 | 2.251.909,54 | Sim |
| `Items Sold` | 112.650 | 112.650 | Sim |
| `Payment Amount` | 16.008.872,12 | 16.008.872,12 | Sim |
| `Order Count` | 99.441 | 99.441 | Sim |
| `Customer Count` | 96.096 | 96.096 | Sim |
| `Delivered Orders` | 96.476 | 96.476 | Sim |
| `Late Orders` | 6.535 | 6.535 | Sim |
| `Review Count` | 99.224 | 99.224 | Sim |
| `Average Order Value` | 137,75 | 13.591.643,70 / 98.666 = 137,75 | Sim |
| `Average Delivery Days` | 12,50 | 1.205.693 / 96.476 = 12,50 | Sim |
| `Late Delivery Rate` | 6,77% | 6.535 / 96.476 = 6,77% | Sim |
| `Freight Ratio` | 16,57% | 2.251.909,54 / 13.591.643,70 = 16,57% | Sim |
| `Average Review Score` | 4,09 | 405.471 / 99.224 = 4,09 | Sim, com ressalva |

Teste das relações com filtro de data: `Revenue` por ano resultou em 49.785,92 (2016), 6.155.806,98 (2017) e 7.386.050,80 (2018), iguais aos valores do banco.

Ressalva: para a nota média não havia um número esperado calculado fora do modelo. O 4,09 foi conferido contra a soma e a contagem das notas dentro do próprio modelo, e a contagem de notas 5 (57.328) bate com o CSV. Para fechar por fora, rode no banco `SELECT AVG(CAST(review_score AS DECIMAL(9,4))) FROM gold.fact_reviews;` e espere 4,0864.

## Decisões

1. **`Revenue` não inclui frete.** É o valor dos produtos. O frete tem medida própria, e o que o cliente pagou de fato está em `Payment Amount`, que inclui frete e juros de parcelamento.
2. **`Average Order Value` usa os pedidos que têm item.** São 98.666 dos 99.441 pedidos. Os 775 sem item (cancelados ou indisponíveis) distorceriam o ticket para baixo.
3. **`Delivered Orders` conta pedidos com data de entrega registrada** (96.476), que é a definição da coluna `is_delivered` da gold (`Is Delivered` no modelo). Atraso e prazo só fazem sentido para eles.
4. **Moeda fixa em R$ no formato**, para o relatório mostrar reais mesmo em um computador configurado em outro idioma.
5. **Medidas em tabela própria**, e não espalhadas pelos fatos. Fica mais fácil de achar, e mover uma medida de pasta não muda nenhuma fórmula.

## Como conferir

1. No Power BI Desktop, painel **Dados**: a tabela `Key Measures` deve aparecer com as quatro pastas.
2. Arraste `Revenue`, `Order Count` e `Average Review Score` para um cartão ou uma tabela e compare com os números acima.
3. Passe o mouse sobre uma medida para ver a descrição.
4. Salve o projeto (Ctrl+S). **As medidas só vão para os arquivos do repositório depois de salvar.**

- [ ] 14 medidas em `Key Measures`, em quatro pastas.
- [ ] Valores conferem com a tabela de validação.
- [ ] Projeto salvo.

## Próxima história

**M-04:** receita real, corrigida pelo IPCA, usando `Monthly Indicators`. A fórmula é proposta pelo Claude e conferida à mão em um mês.
