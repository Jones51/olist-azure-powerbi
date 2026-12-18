# T-03, T-04 e T-05: camada gold (modelo estrela)

Objetivo: montar, a partir do `core`, as tabelas que o Power BI vai importar. São três histórias do backlog feitas juntas, porque uma depende da outra: dimensões (T-03), fatos (T-04) e indicadores econômicos mensais (T-05).

**Custo:** nenhum recurso novo. A carga usa alguns segundos de vCore da cota gratuita do banco.

**Tempo estimado:** 15 minutos.

**Aviso:** o desenho é uma proposta do Claude e, pelo backlog, **a decisão é sua**. Os pontos que merecem a sua opinião estão na seção "Decisões de desenho". O SQL não foi executado pelo Claude no seu banco. Os números esperados vêm dos arquivos CSV e a conferência do passo 3 é o que valida.

## O modelo

![Modelo estrela da camada gold: fato de itens de pedido ao centro, com as dimensões de data, cliente, produto, vendedor e geografia, e os indicadores mensais ligados à data](img/modelo-estrela-gold.png)

O diagrama mostra a estrela principal, a de vendas. Ele foi feito com a skill `diagram-design`, no visual padrão dela. A origem editável é [`img/modelo-estrela-gold.html`](img/modelo-estrela-gold.html) e há também a versão vetorial em [`img/modelo-estrela-gold.svg`](img/modelo-estrela-gold.svg).

O modelo completo tem quatro fatos. Para não virar um emaranhado de linhas, as outras três ficam nesta matriz, que mostra quais dimensões cada fato usa:

| Fato | Data | Cliente | Geografia | Produto | Vendedor |
|---|:---:|:---:|:---:|:---:|:---:|
| `fato_itens_pedido` | Sim | Sim | Sim | Sim | Sim |
| `fato_pedidos` | Sim | Sim | Sim | | |
| `fato_pagamentos` | Sim | Sim | Sim | | |
| `fato_avaliacoes` | Sim | Sim | Sim | | |

Em todas, a data é a da compra e a geografia é a do cliente. A `indicadores_mensais` não liga em fato nenhum: ela liga na `dim_data` pelo mês (`ano_mes`).

| Tabela | Uma linha por | Linhas |
|---|---|---:|
| `gold.dim_data` | dia, de 01/01/2016 a 31/12/2018 | 1.096 |
| `gold.dim_cliente` | cliente único | 96.096 |
| `gold.dim_produto` | produto | 32.951 |
| `gold.dim_vendedor` | vendedor | 3.095 |
| `gold.dim_geografia` | prefixo de CEP | 19.177 |
| `gold.fato_pedidos` | pedido | 99.441 |
| `gold.fato_itens_pedido` | item de pedido | 112.650 |
| `gold.fato_pagamentos` | pagamento de um pedido | 103.886 |
| `gold.fato_avaliacoes` | avaliação de um pedido | 99.224 |
| `gold.indicadores_mensais` | mês, de jan/2016 a dez/2018 | 36 |

Os nomes estão em português porque são os que aparecem no Power BI. As colunas terminadas em `_key` são chaves inteiras, usadas só para os relacionamentos. Elas ficam ocultas no relatório.

## Decisões de desenho

Estas são as escolhas que eu fiz e que você pode mudar. Se concordar com todas, é só seguir para o passo 1.

1. **Cliente é o cliente único, não o cadastro por pedido.** Na fonte, cada pedido gera um `customer_id` novo. A `dim_cliente` usa o `customer_unique_id`, que identifica a pessoa. Assim dá para medir recompra: são 96.096 clientes para 99.441 pedidos. O endereço do cliente na dimensão é o do pedido mais recente.
2. **Uma fato a mais do que o backlog pedia: `fato_pedidos`.** O backlog lista itens, pagamentos e avaliações. Acrescentei uma tabela com uma linha por pedido porque prazo de entrega, atraso e status são do pedido, não do item. Colocar isso na tabela de itens faria um pedido com 3 itens contar 3 vezes na média de dias de entrega. Ela também guarda os 775 pedidos sem itens, que sumiriam da contagem.
3. **A geografia dos fatos é a do cliente.** A `dim_geografia` liga nos fatos pelo local de entrega. O local do vendedor fica dentro da própria `dim_vendedor` (cidade, UF, região e coordenada). Isso evita dois relacionamentos entre a mesma dimensão e a mesma fato, que no Power BI obrigam a deixar um inativo.
4. **Data principal é a da compra.** Todas as fatos ligam na `dim_data` pela data da compra. A `fato_avaliacoes` tem também `data_avaliacao_key`, que pode virar um relacionamento inativo mais adiante, se você quiser analisar por data da avaliação.
5. **A receita inclui todos os status.** A `fato_itens_pedido` traz `status_pedido`, e o filtro de cancelados fica para as medidas DAX, onde a regra de negócio fica visível.
6. **Produto sem categoria vira "sem categoria".** São 610 produtos. As categorias perdem o sublinhado: `cama_mesa_banho` vira `cama mesa banho`.
7. **Prefixos de CEP sem geolocalização entram na dimensão sem coordenada.** São 162. Eles levam cidade e UF do cadastro do cliente ou do vendedor, e assim nenhum fato fica sem chave.
8. **O texto dos comentários das avaliações não vem para o `gold`.** Fica só a nota e o indicador de que houve comentário. O texto continua no `core`, caso você queira uma análise de sentimento com IA mais adiante.
9. **Indicadores:** o IPCA vem como variação do mês e como índice acumulado com base 100 em dezembro de 2015, que permite corrigir valores pela inflação. O dólar vem como média do mês e como valor do último dia útil.

## Passo 1. Criar as tabelas e os procedimentos

No VS Code, conectado ao banco **`sqldb-olist`**, execute nesta ordem:

1. `sql\gold\300_gold_tabelas.sql`
2. `sql\gold\310_gold_procedimentos.sql`

## Passo 2. Carregar

```sql
EXEC gold.usp_carrega_tudo;
```

Deve levar menos de um minuto. O resultado lista as 10 tabelas com a quantidade de linhas, que deve bater com a tabela da seção "O modelo".

## Passo 3. Conferir

Execute `sql\quality\920_confere_gold.sql`. Ele devolve três resultados:

1. Uma lista de verificações. **A coluna `diferenca` deve estar toda zerada.** Role até o fim. Ela cobre a quantidade de linhas, a reconciliação de receita, frete e pagamentos com o `core`, os números de entrega e a garantia de que todo fato encontra a sua dimensão.
2. Os indicadores de três meses, para olhar. O índice do IPCA começa em 101,27 e deve terminar perto de 113,5.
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
| `Invalid object name 'gold.vw_pedido_chaves'` ou procedimento não encontrado | O script 310 parou no meio | Executar o 310 de novo, inteiro |
| `Cannot insert the value NULL into column ...` | Um fato não encontrou a dimensão | Me envie a mensagem completa |
| Diferença diferente de zero na conferência | Regra ou dado diferente do previsto | Me envie o print da linha |

## Próximas histórias

- **T-06:** o Data Factory chama `core.usp_carrega_tudo` e `gold.usp_carrega_tudo` depois da cópia, e uma execução atualiza tudo.
- **Épico 4 (M-01 em diante):** conectar o Power BI Desktop ao `gold` e montar o modelo semântico com o Claude via MCP.
- **T-08 (P2):** dicionário de dados das tabelas `gold`.
