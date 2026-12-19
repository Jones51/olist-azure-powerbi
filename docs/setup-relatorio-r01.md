# R-01: esboço das páginas e tema do relatório

História do Épico 5 (Relatório). Critério de aceite: esboço aprovado de três páginas e arquivo de tema JSON no repositório.

Status: **aprovado em 2026-12-19**. O tema foi importado no Power BI Desktop sem erros.

## O que foi entregue

| Arquivo | O que é |
|---|---|
| `docs/img/report-wireframe.png` | Esboço das três páginas (imagem) |
| `docs/img/report-wireframe.html` | Fonte do esboço |
| `powerbi/themes/olist-theme.json` | Tema do relatório (cores, fontes, estilo dos visuais) |

![Esboço das três páginas](img/report-wireframe.png)

Os blocos cinza e azul são só marcadores de posição. O esboço define o que vai em cada lugar, não a aparência final.

## Decisões de desenho

1. **Três páginas, uma pergunta por página.** Visão executiva (como está o negócio), vendas (de onde vem a receita e quanto a inflação pesa) e entrega e satisfação (o atraso derruba a nota?).
2. **Página em 1280 x 720 (16:9)**, cabeçalho com título, navegação entre páginas e segmentações à direita. Cartões de indicador na primeira faixa, gráfico principal na segunda, detalhes na terceira.
3. **Comparação anual sempre por mês.** As vendas praticamente acabam em agosto de 2018 (setembro tem R$ 145), então comparar o ano de 2018 inteiro com 2017 engana. Os cartões mostram "vs same month last year" usando o grupo de cálculo `Time Intelligence` (itens `PY` e `YoY %`).
4. **Sem gráfico de dois eixos.** Onde há duas medidas de escalas diferentes (dias de entrega e taxa de atraso), são dois gráficos pequenos empilhados com o mesmo eixo de tempo.
5. **Cor com função.** Uma cor principal (azul `#257DE0`) para a medida; a segunda cor (laranja) só entra quando há duas séries, como ano atual e ano anterior. Verde e vermelho ficam reservados para bom e ruim (variação dos cartões, atraso).
6. **Nomes em inglês** nos títulos, seguindo o padrão do projeto.

## Página 1: Executive Overview

Segmentações: `Date[Year]`, `Date[Month]`.

| Visual | Tipo | Campos |
|---|---|---|
| Revenue | Cartão | `[Revenue]`, variação com `Time Intelligence` = `YoY %` |
| Orders | Cartão | `[Order Count]` |
| Average Order Value | Cartão | `[Average Order Value]` |
| Late Delivery Rate | Cartão | `[Late Delivery Rate]` |
| Average Review Score | Cartão | `[Average Review Score]` |
| Revenue by month | Linha | Eixo `Date[Month]`, valor `[Revenue]`, legenda `Time Intelligence` (`Current`, `PY`) |
| Revenue by region | Barras | `Geography[Region]`, `[Revenue]` |
| Top 10 categories by revenue | Barras horizontais | `Product[Category]`, `[Revenue]`, filtro N superiores = 10 |
| Orders by status | Barras horizontais | `Orders[Order Status]`, `[Order Count]` |
| Review score distribution | Colunas | `Reviews[Review Score]`, `[Review Count]` |

## Página 2: Sales

Segmentações: `Date[Year]`, `Date[Month]`, `Product[Category]`, parâmetro Nominal / Real.

| Visual | Tipo | Campos |
|---|---|---|
| Revenue | Cartão | `[Revenue]` |
| Real Revenue | Cartão | `[Real Revenue]` (preços de dez/2018) |
| Inflation Effect | Cartão | `[Inflation Effect]` |
| Freight Ratio | Cartão | `[Freight Ratio]` |
| Revenue over time | Linha | Eixo `Date[Year Month]`, valor = parâmetro de campo (nominal ou real) |
| Revenue by state | Mapa coroplético ou barras | `Geography[State]`, `[Revenue]` |
| Revenue by category | Barras horizontais | `Product[Category]`, `[Revenue]`, 10 maiores |
| Category by period | Matriz | Linhas `Product[Category]`, colunas `Time Intelligence` (`Current`, `PY`, `YoY %`), valor `[Revenue]` |

## Página 3: Delivery & Satisfaction

Segmentações: `Date[Year]`, `Date[Month]`, `Geography[State]`.

| Visual | Tipo | Campos |
|---|---|---|
| Average Delivery Days | Cartão | `[Average Delivery Days]` |
| Late Delivery Rate | Cartão | `[Late Delivery Rate]` |
| Average Review Score | Cartão | `[Average Review Score]` |
| Review Count | Cartão | `[Review Count]` |
| Review score by delivery delay | Colunas (gráfico principal da página) | Faixa de atraso (coluna nova), `[Average Review Score]` |
| Delivery days by month | Linha pequena | `Date[Year Month]`, `[Average Delivery Days]` |
| Late rate by month | Linha pequena | `Date[Year Month]`, `[Late Delivery Rate]` |
| Late delivery rate by state | Barras horizontais, pior primeiro | `Geography[State]`, `[Late Delivery Rate]` |
| Average delivery days by region | Colunas | `Geography[Region]`, `[Average Delivery Days]` |

## O que o modelo ainda precisa para essas páginas

Esses dois itens não existem hoje e entram nas histórias das páginas (R-03 e R-04):

1. **Parâmetro de campo Nominal / Real** (R-03): tabela `Revenue Type` com `[Revenue]` e `[Real Revenue]`.
2. **Faixa de atraso** (R-04): coluna `Orders[Delay Band]` a partir de `Orders[Days Late]`, com as faixas `On time`, `1-3 days late`, `4-7 days late`, `8+ days late` e uma coluna de ordenação. O ideal é criar na `gold.fact_orders` (SQL) e não em DAX, para manter a regra em um lugar só.

Ponto a conferir na R-04: a nota média por faixa de atraso passa pela relação `Reviews` para `Orders`. Se o filtro não chegar da faixa até as avaliações, a alternativa é levar a faixa também para `Reviews` na camada gold.

## Tema

`powerbi/themes/olist-theme.json`, nome "Olist Analytics".

- **Cores de dados (8, em ordem fixa):** `#257DE0`, `#F47230`, `#00B894`, `#F2A600`, `#EE7FAC`, `#008A17`, `#6A4CE2`, `#EC4647`. A paleta foi conferida por script para daltonismo e separação entre cores vizinhas: todas as verificações passaram.
- **Um aviso da verificação:** quatro dessas cores têm contraste abaixo de 3:1 sobre branco. Por isso os gráficos devem ter rótulos de dados ou eixo visível, sem depender só da cor.
- **Bom, neutro, ruim:** `#0AAC23`, `#666666`, `#DC3C3D`.
- **Escala sequencial (mapa, formatação condicional):** `#CCE3FD` até `#0E3D7E`.
- **Fundo:** página `#F5F5F5`, visuais brancos com borda `#E3E3E3` e canto de 6 px.
- **Fonte:** Segoe UI (títulos 12 em Semibold, rótulos 9, valor dos cartões 28).

### Como aplicar no Desktop

1. Abrir `powerbi\OlistAnalytics.pbip`.
2. Guia **Exibição**, seta do grupo **Temas**, **Procurar temas**.
3. Escolher `powerbi\themes\olist-theme.json`.
4. Se o Desktop recusar o arquivo, ele mostra qual propriedade está errada. Me envie a mensagem.

Importado no Desktop em 2026-12-19 sem erros. Em versões recentes do Desktop os temas ficam na guia Design ou no painel Visualizações (Tema), não na guia Exibição.

## Próximo passo

Com o esboço aprovado: R-02 (página Executive Overview). O servidor MCP não cria visuais, então a página é montada à mão no Desktop seguindo a tabela acima, ou com a skill `pbir-report-builder` no Claude Code.
