# P-03: chave inteira `order_key` no lugar do `order_id`

## Por quê

O `order_id` é um texto de 32 caracteres com quase 100 mil valores distintos. Depois dos primeiros cortes ele ainda está em três tabelas do modelo (Orders, Order Items e Reviews), com cerca de 4,6 MB em cada uma, e é usado em duas medidas:

- `Average Order Value`, que conta pedidos distintos em Order Items;
- `Review Score by Delivery`, que leva os pedidos selecionados em Orders para Reviews. É a consulta mais lenta do relatório.

Um inteiro faz o mesmo papel ocupando menos memória e comparando mais rápido. O `order_id` continua na camada gold, para rastrear o pedido até a origem. Só o modelo deixa de carregá-lo.

## Parte 1: banco (você executa)

No VS Code, conectado ao `sqldb-olist`, nesta ordem:

| Passo | Arquivo ou comando | Resultado esperado |
|---|---|---|
| 1 | `sql/migrations/003_add_order_key.sql` | Lista com as quatro tabelas de fatos |
| 2 | `sql/gold/310_gold_procedures.sql` (o arquivo inteiro) | Comandos concluídos sem erro |
| 3 | `EXEC gold.usp_load_all;` | Carga concluída, perto de 1 minuto |
| 4 | `sql/quality/920_check_gold.sql` | Coluna `difference` zerada em todas as linhas |

Se o banco estiver pausado, o primeiro comando pode falhar por tempo esgotado. Basta repetir.

O passo 4 ganhou seis conferências novas (bloco 5b): 99.441 chaves distintas, maior chave igual a 99.441, a mesma chave nas quatro tabelas para o mesmo pedido e 98.666 pedidos com itens.

**Não atualize o modelo no Power BI ainda.** Salve e feche o Desktop depois da Parte 1.

## Parte 2: modelo (Claude aplica com o Desktop fechado)

- Orders, Order Items e Reviews passam a carregar `order_key` (inteiro, oculto, codificação por valor) e deixam de carregar `order_id`.
- Payments não carrega nenhum dos dois.
- As duas medidas passam a usar `order_key`.
- As demais chaves inteiras recebem a indicação de codificação por valor.

## Parte 3: conferência (você executa)

1. Abrir o `.pbip` e clicar em **Atualizar**.
2. Conferir as três páginas. Os números não mudam. Os dois pontos afetados são o cartão de ticket médio na Overview e o gráfico de nota por faixa de atraso na página Delivery & Satisfaction. O Claude confere os valores por consulta antes e depois.
3. Salvar.
4. No DAX Studio, **Advanced > Export Metrics**, salvando como `docs\performance\model-after-order-key.vpax`. O arquivo certo tem a extensão `.vpax`. O `.json` é a exportação do Performance Analyzer.

## Reversão

- Modelo: `git checkout -- powerbi/OlistAnalytics.SemanticModel`.
- Banco: a coluna `order_key` pode ficar, porque nada mais depende dela.
