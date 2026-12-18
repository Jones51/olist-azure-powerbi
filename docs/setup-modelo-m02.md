# M-02: relações do modelo estrela e tabela de datas

**Critério de aceite:** modelo estrela sem relações ambíguas nem bidirecionais.

Nesta história a IA atua direto no modelo. O Claude criou as relações e marcou a tabela de datas pelo servidor MCP de modelagem do Power BI, gravando nos arquivos TMDL do projeto com o Power BI Desktop fechado. A parte humana é abrir o projeto, conferir e aceitar a alteração no Git.

## O que foi criado

![Relações do modelo semântico](img/model-relationships.png)

No diagrama, a linha entre os dois grupos resume 12 relações: cada um dos quatro fatos liga em `Date`, `Customer` e `Geography`. A lista completa está na tabela abaixo.

16 relações, todas de muitos para um e com filtro em direção única (da dimensão para o fato).

| De (muitos) | Coluna | Para (um) | Coluna | Ativa |
|---|---|---|---|---|
| `Orders` | `purchase_date_key` | `Date` | `date_key` | Sim |
| `Orders` | `customer_key` | `Customer` | `customer_key` | Sim |
| `Orders` | `geography_key` | `Geography` | `geography_key` | Sim |
| `Order Items` | `purchase_date_key` | `Date` | `date_key` | Sim |
| `Order Items` | `customer_key` | `Customer` | `customer_key` | Sim |
| `Order Items` | `geography_key` | `Geography` | `geography_key` | Sim |
| `Order Items` | `product_key` | `Product` | `product_key` | Sim |
| `Order Items` | `seller_key` | `Seller` | `seller_key` | Sim |
| `Payments` | `purchase_date_key` | `Date` | `date_key` | Sim |
| `Payments` | `customer_key` | `Customer` | `customer_key` | Sim |
| `Payments` | `geography_key` | `Geography` | `geography_key` | Sim |
| `Reviews` | `purchase_date_key` | `Date` | `date_key` | Sim |
| `Reviews` | `review_date_key` | `Date` | `date_key` | **Não** |
| `Reviews` | `customer_key` | `Customer` | `customer_key` | Sim |
| `Reviews` | `geography_key` | `Geography` | `geography_key` | Sim |
| `Monthly Indicators` | `date_key` | `Date` | `date_key` | Sim |

A tabela `Date` foi marcada como tabela de datas, com `full_date` como coluna de data.

## Decisões

1. **A data principal é a da compra, em todos os fatos.** Assim, um filtro de mês mostra receita, pagamentos e avaliações dos mesmos pedidos.
2. **A data da avaliação fica em uma relação inativa.** Ela é usada só nas medidas que pedirem, com `USERELATIONSHIP`. Duas relações ativas entre `Reviews` e `Date` criariam ambiguidade.
3. **Nenhuma relação entre dimensões.** `Customer` e `Seller` carregam a própria cidade, estado e região, então não ligam em `Geography`. Isso mantém o modelo em estrela, sem floco de neve.
4. **`Monthly Indicators` liga em `Date` pelo primeiro dia do mês.** A relação foi declarada como muitos para um de propósito. O Power BI sugeriria um para um com filtro nos dois sentidos, porque as duas colunas são únicas, e isso quebraria o critério de aceite. Consequência: os indicadores respondem a filtros de ano e mês, não de dia.
5. **Nomes das relações** seguem `<Fato>_<Dimensão>`, por exemplo `OrderItems_Product`.

## Como conferir

1. Abra `powerbi\OlistAnalytics.pbip`. Se o Desktop avisar que os arquivos mudaram fora dele, aceite recarregar.
2. Na **Exibição de modelo**, confira:
   - 16 linhas de relação, todas com `1` do lado da dimensão e `*` do lado do fato, e uma seta só.
   - Uma única linha pontilhada, entre `Reviews` e `Date` (a relação inativa).
   - Nenhuma linha entre duas dimensões.
3. Clique na tabela `Date` com o botão direito > **Marcar como tabela de data**: ela deve aparecer já marcada, com `full_date`.
4. Teste rápido em uma página em branco: uma tabela visual com `Date[year_number]` e a soma de `Order Items[product_amount]` deve mostrar 49.785,92 em 2016, 6.155.806,98 em 2017 e 7.386.050,80 em 2018. Apague o visual depois.
5. Salve o projeto (Ctrl+S).

- [ ] 16 relações, nenhuma bidirecional, uma inativa.
- [ ] `Date` marcada como tabela de datas.
- [ ] Receita por ano confere com o banco.

## Se der erro

| Erro | Causa provável | O que fazer |
|---|---|---|
| O Desktop não abre o projeto e aponta erro em um arquivo `.tmdl` | Alteração nos arquivos não aceita pelo Desktop | Me envie a mensagem. Para voltar ao estado anterior: `git checkout -- powerbi` e `git clean -f powerbi` |
| Aviso de que a coluna do lado "um" tem valores duplicados | Chave repetida em alguma dimensão | Me envie o nome da tabela. A conferência 920 do banco indica que não deveria acontecer |
| `Date` não aparece como tabela de datas | Marcação não reconhecida | Marque pela interface: botão direito em `Date` > Marcar como tabela de data > `full_date` |

## Próxima história

**M-03:** medidas base (receita, pedidos, ticket médio, frete, prazo de entrega, atraso, nota média), em inglês, cada uma validada por consulta DAX contra o `gold`. Para validar, o Power BI Desktop precisa estar aberto com o projeto.
