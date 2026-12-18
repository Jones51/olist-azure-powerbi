-- 920_confere_gold.sql
-- Confere o schema gold (T-03, T-04, T-05). O esperado é a coluna diferenca
-- toda zerada. Os valores esperados vêm dos arquivos CSV (16/12/2026) e são os
-- mesmos já conferidos no core: é a reconciliação pedida na história T-04.

SELECT verificacao, esperado, obtido, obtido - esperado AS diferenca
FROM (
    -- 1. Dimensões: uma linha por entidade.
    SELECT 'dim_data (dias de 2016 a 2018)' AS verificacao, CAST(1096 AS DECIMAL(18,2)) AS esperado, CAST((SELECT COUNT(*) FROM gold.dim_data) AS DECIMAL(18,2)) AS obtido
    UNION ALL SELECT 'dim_cliente (clientes unicos)', 96096, (SELECT COUNT(*) FROM gold.dim_cliente)
    UNION ALL SELECT 'dim_produto', 32951, (SELECT COUNT(*) FROM gold.dim_produto)
    UNION ALL SELECT 'dim_vendedor', 3095, (SELECT COUNT(*) FROM gold.dim_vendedor)
    UNION ALL SELECT 'dim_geografia (19.015 + 162 so do cadastro)', 19177, (SELECT COUNT(*) FROM gold.dim_geografia)
    UNION ALL SELECT 'dim_produto sem categoria', 610, (SELECT COUNT(*) FROM gold.dim_produto WHERE categoria = 'sem categoria')
    UNION ALL SELECT 'dim_geografia sem regiao', 0, (SELECT COUNT(*) FROM gold.dim_geografia WHERE regiao IS NULL)
    UNION ALL SELECT 'soma de qtd_pedidos na dim_cliente', 99441, (SELECT SUM(qtd_pedidos) FROM gold.dim_cliente)
    -- 2. Fatos: granularidade.
    UNION ALL SELECT 'fato_pedidos', 99441, (SELECT COUNT(*) FROM gold.fato_pedidos)
    UNION ALL SELECT 'fato_itens_pedido', 112650, (SELECT COUNT(*) FROM gold.fato_itens_pedido)
    UNION ALL SELECT 'fato_pagamentos', 103886, (SELECT COUNT(*) FROM gold.fato_pagamentos)
    UNION ALL SELECT 'fato_avaliacoes', 99224, (SELECT COUNT(*) FROM gold.fato_avaliacoes)
    -- 3. Reconciliação de valores com o core.
    UNION ALL SELECT 'receita de produtos (itens)', 13591643.70, (SELECT SUM(valor_produto) FROM gold.fato_itens_pedido)
    UNION ALL SELECT 'frete (itens)', 2251909.54, (SELECT SUM(valor_frete) FROM gold.fato_itens_pedido)
    UNION ALL SELECT 'pagamentos', 16008872.12, (SELECT SUM(valor_pagamento) FROM gold.fato_pagamentos)
    UNION ALL SELECT 'receita de produtos (pedidos)', 13591643.70, (SELECT SUM(valor_produtos) FROM gold.fato_pedidos)
    UNION ALL SELECT 'frete (pedidos)', 2251909.54, (SELECT SUM(valor_frete) FROM gold.fato_pedidos)
    UNION ALL SELECT 'valor pago (pedidos)', 16008872.12, (SELECT SUM(valor_pago) FROM gold.fato_pedidos)
    UNION ALL SELECT 'itens somados nos pedidos', 112650, (SELECT SUM(qtd_itens) FROM gold.fato_pedidos)
    -- 4. Entrega.
    UNION ALL SELECT 'pedidos com data de entrega', 96476, (SELECT COUNT(*) FROM gold.fato_pedidos WHERE entregue = 1)
    UNION ALL SELECT 'pedidos entregues com atraso', 6535, (SELECT COUNT(*) FROM gold.fato_pedidos WHERE entregue_com_atraso = 1)
    UNION ALL SELECT 'soma de dias ate a entrega', 1205693, (SELECT SUM(dias_ate_entrega) FROM gold.fato_pedidos)
    UNION ALL SELECT 'pedidos sem itens', 775, (SELECT COUNT(*) FROM gold.fato_pedidos WHERE qtd_itens = 0)
    UNION ALL SELECT 'avaliacoes nota 5', 57328, (SELECT COUNT(*) FROM gold.fato_avaliacoes WHERE nota = 5)
    -- 5. Chaves: todo fato encontra a sua dimensão. Esperado zero.
    UNION ALL SELECT 'itens sem data na dim_data', 0, (SELECT COUNT(*) FROM gold.fato_itens_pedido AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_data AS d WHERE d.data_key = f.data_compra_key))
    UNION ALL SELECT 'pedidos sem data na dim_data', 0, (SELECT COUNT(*) FROM gold.fato_pedidos AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_data AS d WHERE d.data_key = f.data_compra_key))
    UNION ALL SELECT 'avaliacoes sem data na dim_data', 0, (SELECT COUNT(*) FROM gold.fato_avaliacoes AS f WHERE f.data_avaliacao_key IS NULL OR NOT EXISTS (SELECT 1 FROM gold.dim_data AS d WHERE d.data_key = f.data_avaliacao_key))
    UNION ALL SELECT 'itens sem cliente', 0, (SELECT COUNT(*) FROM gold.fato_itens_pedido AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_cliente AS d WHERE d.cliente_key = f.cliente_key))
    UNION ALL SELECT 'itens sem produto', 0, (SELECT COUNT(*) FROM gold.fato_itens_pedido AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_produto AS d WHERE d.produto_key = f.produto_key))
    UNION ALL SELECT 'itens sem vendedor', 0, (SELECT COUNT(*) FROM gold.fato_itens_pedido AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_vendedor AS d WHERE d.vendedor_key = f.vendedor_key))
    UNION ALL SELECT 'itens sem geografia', 0, (SELECT COUNT(*) FROM gold.fato_itens_pedido AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_geografia AS d WHERE d.geografia_key = f.geografia_key))
    -- 6. Indicadores: uma linha por mês, todos preenchidos.
    UNION ALL SELECT 'indicadores_mensais (meses)', 36, (SELECT COUNT(*) FROM gold.indicadores_mensais)
    UNION ALL SELECT 'meses sem IPCA ou sem dolar', 0, (SELECT COUNT(*) FROM gold.indicadores_mensais WHERE ipca_mes_pct IS NULL OR ipca_indice IS NULL OR dolar_medio IS NULL OR dolar_fim_mes IS NULL)
    UNION ALL SELECT 'IPCA de jan/2016 (%)', 1.27, (SELECT ipca_mes_pct FROM gold.indicadores_mensais WHERE ano_mes = '2016-01')
    UNION ALL SELECT 'IPCA de dez/2018 (%)', 0.15, (SELECT ipca_mes_pct FROM gold.indicadores_mensais WHERE ano_mes = '2018-12')
    UNION ALL SELECT 'dolar no fim de dez/2018', 3.8748, (SELECT dolar_fim_mes FROM gold.indicadores_mensais WHERE ano_mes = '2018-12')
) AS v;

-- 7. Para olhar: indicadores do primeiro e do último mês e de um mês do meio.
--    O índice do IPCA começa em 101,27 (jan/2016) e deve terminar perto de 113,5,
--    que é a inflação acumulada de 2016 a 2018 (cerca de 13,5%).
SELECT ano_mes, ipca_mes_pct, ipca_indice, dolar_medio, dolar_fim_mes
FROM gold.indicadores_mensais
WHERE ano_mes IN ('2016-01', '2017-06', '2018-12')
ORDER BY ano_mes;

-- 8. Para olhar: receita por ano, lida como o Power BI vai ler (fato + dim_data).
SELECT d.ano, COUNT(DISTINCT f.pedido_id) AS pedidos, SUM(f.valor_produto) AS receita_produtos
FROM gold.fato_itens_pedido AS f
JOIN gold.dim_data AS d ON d.data_key = f.data_compra_key
GROUP BY d.ano
ORDER BY d.ano;
