# M-05: grupo de cálculo de inteligência de tempo

**Critério de aceite:** os itens funcionam sobre qualquer medida base.

O Claude criou o grupo de cálculo pelo servidor MCP de modelagem, com o modelo aberto no Power BI Desktop, e validou os itens com consultas DAX. A parte humana é conferir em um visual e salvar.

## O que foi criado

O grupo de cálculo `Time Intelligence`, com cinco itens. Um grupo de cálculo aplica a mesma lógica sobre qualquer medida: em vez de criar "Revenue YTD", "Order Count YTD", "Freight YTD" e assim por diante, existe um único item `YTD` que serve para todas.

| Item | O que faz | Fórmula |
|---|---|---|
| `Current` | A medida como ela é | `SELECTEDMEASURE ()` |
| `YTD` | Acumulado do ano até a última data do filtro | `CALCULATE ( SELECTEDMEASURE (), DATESYTD ( 'Date'[Date] ) )` |
| `PY` | Mesmo período do ano anterior | `CALCULATE ( SELECTEDMEASURE (), SAMEPERIODLASTYEAR ( 'Date'[Date] ) )` |
| `YoY` | Diferença para o ano anterior | atual menos `PY`, em branco se faltar um dos lados |
| `YoY %` | Variação percentual sobre o ano anterior | `YoY` dividido por `PY`, formato `0.0%` |

## Validação

Consultas executadas no modelo em 19/12/2026. Cada item foi comparado com o mesmo número calculado sem o grupo.

| Teste | Com o grupo | Calculado direto | Confere |
|---|---|---|---|
| `Revenue`, `YTD`, março de 2018 | 2.777.422,51 | jan + fev + mar de 2018 = 2.777.422,51 | Sim |
| `Revenue`, `PY`, março de 2018 | 374.344,30 | `Revenue` de março de 2017 = 374.344,30 | Sim |
| `Revenue`, `YoY`, março de 2018 | 608.869,14 | 983.213,44 − 374.344,30 = 608.869,14 | Sim |
| `Revenue`, `YoY %`, março de 2018 | 162,6% | 608.869,14 ÷ 374.344,30 = 162,6% | Sim |
| `Revenue`, `PY`, ano de 2018 | 6.155.806,98 | `Revenue` de 2017 = 6.155.806,98 | Sim |
| `Order Count`, `PY`, ano de 2018 | 45.101 | `Order Count` de 2017 = 45.101 | Sim |
| `Order Count`, `YoY %`, ano de 2018 | 19,8% | (54.011 − 45.101) ÷ 45.101 = 19,8% | Sim |
| `Average Review Score`, `PY`, ano de 2018 | 4,09 | nota média de 2017 = 4,09 | Sim |
| `Revenue`, `PY` e `YoY`, ano de 2016 | em branco | não há 2015 nos dados | Sim |
| `Revenue` sem item selecionado | 13.591.643,70 | igual a antes do grupo | Sim |

O teste com `Order Count` e `Average Review Score` é o que atende o critério de aceite: os itens funcionam em medidas de soma, de contagem e de média.

## Decisões

1. **`YoY` e `YoY %` ficam em branco quando falta um dos lados.** Em 2016 não há ano anterior, e mostrar "crescimento de 100%" ou um valor negativo enganaria.
2. **`YoY %` troca o formato para percentual**, qualquer que seja a medida. Os outros itens mantêm o formato da medida original.
3. **Comparação pelo calendário completo.** A tabela `Date` cobre 2016 a 2018 inteiros, que é o que as funções de tempo do DAX exigem.
4. **Atenção ao ler 2018.** As vendas praticamente terminam em agosto de 2018 (setembro tem só R$ 145,00). Comparar o ano de 2018 com 2017 inteiro compara 8 meses com 12, então no relatório a comparação anual deve ser feita por mês ou até agosto.

## Efeito colateral

Ao criar um grupo de cálculo, o Power BI desliga as medidas implícitas (a soma automática ao arrastar uma coluna numérica). Como a M-07 já deixou o modelo só com medidas explícitas, nada muda no uso.

## Como conferir

1. No Power BI Desktop, crie uma **matriz**: `Date[Year Month]` nas linhas, `Time Intelligence[Time Intelligence]` nas colunas e `Revenue` nos valores.
2. Na linha `2018-03`, compare com a tabela de validação acima.
3. Troque `Revenue` por `Order Count`: as colunas continuam funcionando.
4. Apague o visual de teste e salve (Ctrl+S).

- [ ] Cinco itens aparecem em `Time Intelligence`.
- [ ] Março de 2018 confere com a validação.
- [ ] Projeto salvo.
