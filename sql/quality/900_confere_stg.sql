-- 900_confere_stg.sql
-- Confere a carga de staging contra o inventário (docs/dados-olist-inventario.md).
-- O resultado esperado é a coluna diferenca toda zerada.

SELECT tabela, esperado, carregado, carregado - esperado AS diferenca
FROM (

    SELECT 'olist_customers' AS tabela, 99441 AS esperado, (SELECT COUNT(*) FROM stg.olist_customers) AS carregado
    UNION ALL
    SELECT 'olist_geolocation' AS tabela, 1000163 AS esperado, (SELECT COUNT(*) FROM stg.olist_geolocation) AS carregado
    UNION ALL
    SELECT 'olist_order_items' AS tabela, 112650 AS esperado, (SELECT COUNT(*) FROM stg.olist_order_items) AS carregado
    UNION ALL
    SELECT 'olist_order_payments' AS tabela, 103886 AS esperado, (SELECT COUNT(*) FROM stg.olist_order_payments) AS carregado
    UNION ALL
    SELECT 'olist_order_reviews' AS tabela, 99224 AS esperado, (SELECT COUNT(*) FROM stg.olist_order_reviews) AS carregado
    UNION ALL
    SELECT 'olist_orders' AS tabela, 99441 AS esperado, (SELECT COUNT(*) FROM stg.olist_orders) AS carregado
    UNION ALL
    SELECT 'olist_products' AS tabela, 32951 AS esperado, (SELECT COUNT(*) FROM stg.olist_products) AS carregado
    UNION ALL
    SELECT 'olist_sellers' AS tabela, 3095 AS esperado, (SELECT COUNT(*) FROM stg.olist_sellers) AS carregado
    UNION ALL
    SELECT 'olist_category_translation' AS tabela, 71 AS esperado, (SELECT COUNT(*) FROM stg.olist_category_translation) AS carregado
    UNION ALL
    SELECT 'bcb_sgs (433 IPCA)', 36, (SELECT COUNT(*) FROM stg.bcb_sgs WHERE serie_codigo = '433')
) AS c
ORDER BY tabela;

-- A série do dólar não tem total fixo no inventário (cerca de 750 dias úteis).
SELECT serie_codigo, COUNT(*) AS registros, MIN(_source_file) AS arquivo
FROM stg.bcb_sgs
GROUP BY serie_codigo;
