-- 910_confere_core.sql
-- Confere o schema core (história T-01) contra números calculados direto nos
-- arquivos CSV em 16/12/2026. O esperado é a coluna diferenca toda zerada.

-- 1. Contagem de linhas por tabela.
SELECT verificacao, esperado, obtido, obtido - esperado AS diferenca
FROM (
    SELECT 'linhas customers' AS verificacao, CAST(99441 AS DECIMAL(18,2)) AS esperado, CAST((SELECT COUNT(*) FROM core.customers) AS DECIMAL(18,2)) AS obtido
    UNION ALL SELECT 'linhas sellers', 3095, (SELECT COUNT(*) FROM core.sellers)
    UNION ALL SELECT 'linhas geolocation (1 por prefixo de CEP)', 19015, (SELECT COUNT(*) FROM core.geolocation)
    UNION ALL SELECT 'linhas category_translation (71 + 2 manuais)', 73, (SELECT COUNT(*) FROM core.category_translation)
    UNION ALL SELECT 'linhas products', 32951, (SELECT COUNT(*) FROM core.products)
    UNION ALL SELECT 'linhas orders', 99441, (SELECT COUNT(*) FROM core.orders)
    UNION ALL SELECT 'linhas order_items', 112650, (SELECT COUNT(*) FROM core.order_items)
    UNION ALL SELECT 'linhas order_payments', 103886, (SELECT COUNT(*) FROM core.order_payments)
    UNION ALL SELECT 'linhas order_reviews', 99224, (SELECT COUNT(*) FROM core.order_reviews)
    UNION ALL SELECT 'linhas bcb_sgs serie 433 (IPCA)', 36, (SELECT COUNT(*) FROM core.bcb_sgs WHERE serie_codigo = 433)
    UNION ALL SELECT 'linhas bcb_sgs serie 1 (dolar)', 750, (SELECT COUNT(*) FROM core.bcb_sgs WHERE serie_codigo = 1)
    -- 2. Totais em dinheiro: provam que a conversão de texto para número não perdeu nada.
    UNION ALL SELECT 'soma price (R$)', 13591643.70, (SELECT SUM(price) FROM core.order_items)
    UNION ALL SELECT 'soma freight_value (R$)', 2251909.54, (SELECT SUM(freight_value) FROM core.order_items)
    UNION ALL SELECT 'soma payment_value (R$)', 16008872.12, (SELECT SUM(payment_value) FROM core.order_payments)
    -- 3. Regras de limpeza.
    UNION ALL SELECT 'clientes unicos (customer_unique_id)', 96096, (SELECT COUNT(DISTINCT customer_unique_id) FROM core.customers)
    UNION ALL SELECT 'pedidos entregues (delivered)', 96478, (SELECT COUNT(*) FROM core.orders WHERE order_status = 'delivered')
    UNION ALL SELECT 'pedidos sem data de entrega ao cliente', 2965, (SELECT COUNT(*) FROM core.orders WHERE order_delivered_customer_at IS NULL)
    UNION ALL SELECT 'pedidos sem data de aprovacao', 160, (SELECT COUNT(*) FROM core.orders WHERE order_approved_at IS NULL)
    UNION ALL SELECT 'produtos sem categoria', 610, (SELECT COUNT(*) FROM core.products WHERE product_category_name IS NULL)
    UNION ALL SELECT 'produtos sem peso', 2, (SELECT COUNT(*) FROM core.products WHERE product_weight_g IS NULL)
    UNION ALL SELECT 'avaliacoes nota 5', 57328, (SELECT COUNT(*) FROM core.order_reviews WHERE review_score = 5)
    UNION ALL SELECT 'prefixos de CEP sem coordenada valida', 5, (SELECT COUNT(*) FROM core.geolocation WHERE latitude IS NULL)
    -- 4. Integridade entre tabelas: o esperado é zero em todas.
    UNION ALL SELECT 'categorias de produto sem traducao', 0, (SELECT COUNT(*) FROM core.products AS p WHERE p.product_category_name IS NOT NULL AND NOT EXISTS (SELECT 1 FROM core.category_translation AS t WHERE t.product_category_name = p.product_category_name))
    UNION ALL SELECT 'pedidos sem cliente', 0, (SELECT COUNT(*) FROM core.orders AS o WHERE NOT EXISTS (SELECT 1 FROM core.customers AS c WHERE c.customer_id = o.customer_id))
    UNION ALL SELECT 'itens sem pedido', 0, (SELECT COUNT(*) FROM core.order_items AS i WHERE NOT EXISTS (SELECT 1 FROM core.orders AS o WHERE o.order_id = i.order_id))
    UNION ALL SELECT 'itens sem produto', 0, (SELECT COUNT(*) FROM core.order_items AS i WHERE NOT EXISTS (SELECT 1 FROM core.products AS p WHERE p.product_id = i.product_id))
    UNION ALL SELECT 'itens sem vendedor', 0, (SELECT COUNT(*) FROM core.order_items AS i WHERE NOT EXISTS (SELECT 1 FROM core.sellers AS s WHERE s.seller_id = i.seller_id))
    UNION ALL SELECT 'pagamentos sem pedido', 0, (SELECT COUNT(*) FROM core.order_payments AS p WHERE NOT EXISTS (SELECT 1 FROM core.orders AS o WHERE o.order_id = p.order_id))
    UNION ALL SELECT 'avaliacoes sem pedido', 0, (SELECT COUNT(*) FROM core.order_reviews AS r WHERE NOT EXISTS (SELECT 1 FROM core.orders AS o WHERE o.order_id = r.order_id))
) AS v;

-- 5. Período dos pedidos. Esperado: de 2016-09-04 21:15:19 a 2018-10-17 17:30:18.
SELECT MIN(order_purchase_at) AS primeira_compra, MAX(order_purchase_at) AS ultima_compra FROM core.orders;

-- 6. Fatos conhecidos da fonte, que não são erro e ficam para a camada gold decidir:
--    775 pedidos sem itens, 1 pedido sem pagamento, 157 prefixos de CEP de
--    clientes e 7 de vendedores sem geolocalização.
SELECT 'pedidos sem itens' AS fato, COUNT(*) AS quantidade FROM core.orders AS o WHERE NOT EXISTS (SELECT 1 FROM core.order_items AS i WHERE i.order_id = o.order_id)
UNION ALL
SELECT 'pedidos sem pagamento', COUNT(*) FROM core.orders AS o WHERE NOT EXISTS (SELECT 1 FROM core.order_payments AS p WHERE p.order_id = o.order_id)
UNION ALL
SELECT 'prefixos de CEP de clientes sem geolocalizacao', COUNT(DISTINCT c.customer_zip_code_prefix) FROM core.customers AS c WHERE NOT EXISTS (SELECT 1 FROM core.geolocation AS g WHERE g.zip_code_prefix = c.customer_zip_code_prefix)
UNION ALL
SELECT 'prefixos de CEP de vendedores sem geolocalizacao', COUNT(DISTINCT s.seller_zip_code_prefix) FROM core.sellers AS s WHERE NOT EXISTS (SELECT 1 FROM core.geolocation AS g WHERE g.zip_code_prefix = s.seller_zip_code_prefix);
