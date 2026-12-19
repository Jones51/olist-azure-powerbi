# M-04: receita real, corrigida pelo IPCA

**Critério de aceite:** valor de um mês conferido manualmente.

O Claude propôs a fórmula e criou a medida pelo servidor MCP de modelagem, com o modelo aberto no Power BI Desktop. A parte humana é conferir a conta de um mês, que está aberta abaixo, e salvar o projeto.

## O que foi criado

Duas medidas na tabela `Key Measures`, pasta `Inflation`.

| Medida | O que mostra |
|---|---|
| `Real Revenue` | Receita corrigida pela inflação, a preços de dezembro de 2018 |
| `Inflation Effect` | `Real Revenue` menos `Revenue`: quanto a correção acrescenta |

## A ideia

R$ 100 vendidos em janeiro de 2017 valiam mais do que R$ 100 vendidos em agosto de 2018, porque os preços subiram no meio do caminho. Para comparar meses de forma justa, a receita de cada mês é levada para os preços de um mesmo mês de referência:

```
receita real do mês = receita do mês × índice do mês de referência ÷ índice do mês
```

O índice vem de `Monthly Indicators[ipca_index]`, que acumula o IPCA mensal do Banco Central com base 100 em dezembro de 2015. O mês de referência é o último da série, dezembro de 2018, com índice 113,519070.

## A fórmula

```dax
Real Revenue =
VAR RefMonth =
    CALCULATE ( MAX ( 'Monthly Indicators'[year_month] ), REMOVEFILTERS () )
VAR RefIndex =
    CALCULATE (
        MAX ( 'Monthly Indicators'[ipca_index] ),
        REMOVEFILTERS (),
        'Monthly Indicators'[year_month] = RefMonth
    )
RETURN
    SUMX (
        VALUES ( 'Date'[year_month] ),
        VAR MonthIndex =
            CALCULATE ( MAX ( 'Monthly Indicators'[ipca_index] ) )
        RETURN
            DIVIDE ( [Revenue] * RefIndex, MonthIndex )
    )
```

Como ler:

1. `RefMonth` e `RefIndex` buscam o último mês da série e o índice dele, ignorando qualquer filtro do relatório. Por isso a referência é sempre dezembro de 2018, mesmo quando a página está filtrada em outro período.
2. O `SUMX` percorre os meses que estão no filtro, um por vez. A correção precisa ser feita mês a mês: corrigir o total de um ano com um índice só daria um número errado.
3. Para cada mês, `MonthIndex` é o índice daquele mês, e a receita é multiplicada pela razão entre os dois índices.

## Conferência manual de um mês

Novembro de 2017, o mês de maior receita (Black Friday):

| Item | Valor |
|---|---|
| Receita nominal de nov/2017 | 1.010.271,37 |
| Índice de nov/2017 | 108,941394 |
| Índice de dez/2018 (referência) | 113,519070 |
| Razão 113,519070 ÷ 108,941394 | 1,042020 |
| Receita real: 1.010.271,37 × 1,042020 | **1.052.722,59** |
| Resultado da medida `Real Revenue` | **1.052.722,59** |

Para refazer no banco:

```sql
SELECT year_month, ipca_index
FROM gold.monthly_indicators
WHERE year_month IN ('2017-11', '2018-12');
```

## Totais

| Período | `Revenue` | `Real Revenue` |
|---|---|---|
| 2016 | 49.785,92 | 53.429,18 |
| 2017 | 6.155.806,98 | 6.457.959,54 |
| 2018 | 7.386.050,80 | 7.550.531,93 |
| Total | 13.591.643,70 | 14.061.920,65 |

A soma dos três anos fecha com o total (14.061.920,65), e o `Inflation Effect` total é de 470.276,95, ou 3,5% sobre a receita nominal.

## Decisões

1. **Referência em dezembro de 2018**, o último mês da série de indicadores, e não o último mês com venda. É um fim de ano, fácil de explicar: "a preços de dezembro de 2018".
2. **Referência fixa, que ignora filtros.** Se a referência acompanhasse o filtro, o mesmo mês mostraria valores reais diferentes em cada página do relatório.
3. **Correção pelo mês da compra**, a mesma data que liga os fatos em `Date`.
4. **Só a receita foi corrigida.** Frete e pagamentos podem ganhar versão real depois, com a mesma lógica. Na M-06 essa lógica vira uma função reutilizável.

## Como conferir

1. No Power BI Desktop, monte uma tabela com `Date[year_month]`, `Revenue` e `Real Revenue`.
2. Confira a linha `2017-11` com a tabela de conferência acima.
3. Veja que em todo mês a receita real é maior ou igual à nominal, e que a diferença diminui conforme o mês se aproxima de dezembro de 2018.
4. Apague o visual de teste e salve o projeto (Ctrl+S).

- [ ] `Real Revenue` de nov/2017 = 1.052.722,59.
- [ ] Total de `Real Revenue` = 14.061.920,65.
- [ ] Projeto salvo.

## Próximas histórias

- **M-07** (prioridade 1): organizar o modelo. Ocultar chaves e colunas técnicas, ajustar tipos e agregações padrão, pastas e formatos.
- **M-08:** descrições de tabelas e colunas.
- M-05 e M-06 são prioridade 2: grupo de cálculo de inteligência de tempo e funções DAX reutilizáveis.
