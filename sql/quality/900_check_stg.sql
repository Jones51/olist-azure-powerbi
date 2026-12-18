-- 900_check_stg.sql
-- Checks the staging load against the inventory (docs/dados-olist-inventario.md).
-- Expected result: the difference column is zero on every row.

SELECT table_name, expected, loaded, loaded - expected AS difference
FROM (
    SELECT 'olist_customers' AS table_name, 99441 AS expected, (SELECT COUNT(*) FROM stg.olist_customers) AS loaded
    UNION ALL SELECT 'olist_geolocation', 1000163, (SELECT COUNT(*) FROM stg.olist_geolocation)
    UNION ALL SELECT 'olist_order_items', 112650, (SELECT COUNT(*) FROM stg.olist_order_items)
    UNION ALL SELECT 'olist_order_payments', 103886, (SELECT COUNT(*) FROM stg.olist_order_payments)
    UNION ALL SELECT 'olist_order_reviews', 99224, (SELECT COUNT(*) FROM stg.olist_order_reviews)
    UNION ALL SELECT 'olist_orders', 99441, (SELECT COUNT(*) FROM stg.olist_orders)
    UNION ALL SELECT 'olist_products', 32951, (SELECT COUNT(*) FROM stg.olist_products)
    UNION ALL SELECT 'olist_sellers', 3095, (SELECT COUNT(*) FROM stg.olist_sellers)
    UNION ALL SELECT 'olist_category_translation', 71, (SELECT COUNT(*) FROM stg.olist_category_translation)
    UNION ALL SELECT 'bcb_sgs (433 IPCA)', 36, (SELECT COUNT(*) FROM stg.bcb_sgs WHERE series_code = '433')
    UNION ALL SELECT 'bcb_sgs (1 USD)', 750, (SELECT COUNT(*) FROM stg.bcb_sgs WHERE series_code = '1')
) AS c
ORDER BY table_name;

SELECT series_code, COUNT(*) AS row_count, MIN(_source_file) AS source_file
FROM stg.bcb_sgs
GROUP BY series_code;
