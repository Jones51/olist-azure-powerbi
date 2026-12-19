# M-07: organização do modelo

**Critério de aceite:** nenhuma medida solta e nenhuma chave visível ao usuário.

O Claude aplicou 75 ajustes de coluna em lote pelo servidor MCP de modelagem, nos arquivos TMDL, com o Power BI Desktop fechado. Depois, com o Desktop aberto, renomeou as 55 colunas visíveis e validou as 16 medidas, que mantiveram exatamente os mesmos valores (o Power BI atualiza as fórmulas sozinho ao renomear). A parte humana é abrir o projeto e conferir.

## O que mudou

| Ajuste | Onde | Por quê |
|---|---|---|
| Colunas ocultas | Todas as `_key`, os identificadores da origem (`order_id`, `review_id`, `product_id`, `seller_id`, `customer_unique_id`), `order_item_number` e `payment_sequence` | Servem para relações e contagens, não para o usuário arrastar para um visual |
| Valores ocultos | Colunas `_amount` dos fatos | O usuário usa as medidas (`Revenue`, `Freight`, `Payment Amount`), que têm formato e descrição |
| Agregação padrão "não resumir" | Todas as colunas numéricas | Evita somas sem sentido, como soma de ano, de nota ou de latitude |
| Ordenação | `Month` por `Month Number`, `Day of Week` por `Day of Week Number` | Janeiro antes de fevereiro, e não em ordem alfabética |
| Categoria de dados | `city`, `state`, `latitude`, `longitude` em `Customer`, `Geography` e `Seller` | O Power BI reconhece os campos para mapas |
| Formato | Datas em formato curto, índice IPCA com 3 casas, dólar com 4 casas | Leitura mais limpa |
| Nomes de negócio | 55 colunas visíveis, por exemplo `year_month` → `Year Month`, `order_status` → `Order Status`, `weight_g` → `Weight (g)` | Quem monta o relatório lê nomes de negócio, não nomes de banco. As colunas ocultas mantêm o nome técnico |

As medidas já estavam organizadas desde a M-03: todas em `Key Measures`, em pastas, com formato e descrição.

## O que ficou de fora

- **Tipo decimal fixo nas colunas de valor.** Elas continuam como decimal de ponto flutuante. A troca de tipo precisa ser feita junto com o Power Query e uma atualização dos dados, e é mais segura pela interface do Desktop. O efeito prático é nenhum, porque as medidas já mostram duas casas e os totais conferem com o banco.
- **Cultura do modelo**, que segue em português do Brasil.

## Como conferir

1. Abra `powerbi\OlistAnalytics.pbip`.
2. No painel **Dados**, abra `Orders`: não deve aparecer nenhuma coluna terminada em `_key`, `_id` ou `_amount`.
3. Monte um visual com `Date[Month]` e `Revenue`: os meses devem aparecer em ordem de calendário.
4. Arraste `Date[Year]` para uma tabela: deve aparecer 2016, 2017 e 2018, e não a soma.
5. Confirme que `Revenue` continua em 13.591.643,70.
6. Apague o visual de teste e salve.

- [ ] Nenhuma chave ou identificador visível.
- [ ] Meses e dias da semana em ordem.
- [ ] Medidas com os mesmos valores de antes.

Para desfazer, com o Desktop fechado: `git checkout -- powerbi`.
