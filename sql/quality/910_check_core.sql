-- 910_check_core.sql
-- Checks the core schema (story T-01) against figures computed straight from the
-- CSV files on 2026-12-16. Expected: the difference column is zero on every row.

SELECT check_name, expected, actual, actual - expected AS difference
FROM (
    -- 1. Row count per table.
    SELECT 'rows customers' AS check_name, CAST(99441 AS DECIMAL(18,2)) AS expected, CAST((SELECT COUNT(*) FROM core.customers) AS DECIMAL(18,2)) AS actual
    UNION ALL SELECT 'rows sellers', 3095, (SELECT COUNT(*) FROM core.sellers)
    UNION ALL SELECT 'rows geolocation (1 per zip code prefix)', 19015, (SELECT COUNT(*) FROM core.geolocation)
    UNION ALL SELECT 'rows category_translation (71 + 2 manual)', 73, (SELECT COUNT(*) FROM core.category_translation)
    UNION ALL SELECT 'rows products', 32951, (SELECT COUNT(*) FROM core.products)
    UNION ALL SELECT 'rows orders', 99441, (SELECT COUNT(*) FROM core.orders)
    UNION ALL SELECT 'rows order_items', 112650, (SELECT COUNT(*) FROM core.order_items)
    UNION ALL SELECT 'rows order_payments', 103886, (SELECT COUNT(*) FROM core.order_payments)
    UNION ALL SELECT 'rows order_reviews', 99224, (SELECT COUNT(*) FROM core.order_reviews)
    UNION ALL SELECT 'rows bcb_sgs series 433 (IPCA)', 36, (SELECT COUNT(*) FROM core.bcb_sgs WHERE series_code = 433)
    UNION ALL SELECT 'rows bcb_sgs series 1 (USD)', 750, (SELECT COUNT(*) FROM core.bcb_sgs WHERE series_code = 1)
    -- 2. Money totals: they prove the text-to-number conversion lost nothing.
    UNION ALL SELECT 'sum price (BRL)', 13591643.70, (SELECT SUM(price) FROM core.order_items)
    UNION ALL SELECT 'sum freight_value (BRL)', 2251909.54, (SELECT SUM(freight_value) FROM core.order_items)
    UNION ALL SELECT 'sum payment_value (BRL)', 16008872.12, (SELECT SUM(payment_value) FROM core.order_payments)
    -- 3. Cleaning rules.
    UNION ALL SELECT 'unique customers (customer_unique_id)', 96096, (SELECT COUNT(DISTINCT customer_unique_id) FROM core.customers)
    UNION ALL SELECT 'delivered orders', 96478, (SELECT COUNT(*) FROM core.orders WHERE order_status = 'delivered')
    UNION ALL SELECT 'orders without a delivery-to-customer date', 2965, (SELECT COUNT(*) FROM core.orders WHERE order_delivered_customer_at IS NULL)
    UNION ALL SELECT 'orders without an approval date', 160, (SELECT COUNT(*) FROM core.orders WHERE order_approved_at IS NULL)
    UNION ALL SELECT 'products without a category', 610, (SELECT COUNT(*) FROM core.products WHERE product_category_name IS NULL)
    UNION ALL SELECT 'products without weight', 2, (SELECT COUNT(*) FROM core.products WHERE product_weight_g IS NULL)
    UNION ALL SELECT 'reviews with score 5', 57328, (SELECT COUNT(*) FROM core.order_reviews WHERE review_score = 5)
    UNION ALL SELECT 'zip code prefixes without valid coordinates', 5, (SELECT COUNT(*) FROM core.geolocation WHERE latitude IS NULL)
    -- 4. Integrity across tables: zero is expected on all of them.
    UNION ALL SELECT 'product categories without translation', 0, (SELECT COUNT(*) FROM core.products AS p WHERE p.product_category_name IS NOT NULL AND NOT EXISTS (SELECT 1 FROM core.category_translation AS t WHERE t.product_category_name = p.product_category_name))
    UNION ALL SELECT 'orders without customer', 0, (SELECT COUNT(*) FROM core.orders AS o WHERE NOT EXISTS (SELECT 1 FROM core.customers AS c WHERE c.customer_id = o.customer_id))
    UNION ALL SELECT 'items without order', 0, (SELECT COUNT(*) FROM core.order_items AS i WHERE NOT EXISTS (SELECT 1 FROM core.orders AS o WHERE o.order_id = i.order_id))
    UNION ALL SELECT 'items without product', 0, (SELECT COUNT(*) FROM core.order_items AS i WHERE NOT EXISTS (SELECT 1 FROM core.products AS p WHERE p.product_id = i.product_id))
    UNION ALL SELECT 'items without seller', 0, (SELECT COUNT(*) FROM core.order_items AS i WHERE NOT EXISTS (SELECT 1 FROM core.sellers AS s WHERE s.seller_id = i.seller_id))
    UNION ALL SELECT 'payments without order', 0, (SELECT COUNT(*) FROM core.order_payments AS p WHERE NOT EXISTS (SELECT 1 FROM core.orders AS o WHERE o.order_id = p.order_id))
    UNION ALL SELECT 'reviews without order', 0, (SELECT COUNT(*) FROM core.order_reviews AS r WHERE NOT EXISTS (SELECT 1 FROM core.orders AS o WHERE o.order_id = r.order_id))
) AS v;

-- 5. Order period. Expected: from 2016-09-04 21:15:19 to 2018-10-17 17:30:18.
SELECT MIN(order_purchase_at) AS first_purchase, MAX(order_purchase_at) AS last_purchase FROM core.orders;

-- 6. Known facts of the source. They are not errors and are left for the gold
--    layer to decide: 775 orders without items, 1 order without payment, 157
--    customer and 7 seller zip code prefixes without geolocation.
SELECT 'orders without items' AS known_fact, COUNT(*) AS quantity FROM core.orders AS o WHERE NOT EXISTS (SELECT 1 FROM core.order_items AS i WHERE i.order_id = o.order_id)
UNION ALL
SELECT 'orders without payment', COUNT(*) FROM core.orders AS o WHERE NOT EXISTS (SELECT 1 FROM core.order_payments AS p WHERE p.order_id = o.order_id)
UNION ALL
SELECT 'customer zip code prefixes without geolocation', COUNT(DISTINCT c.customer_zip_code_prefix) FROM core.customers AS c WHERE NOT EXISTS (SELECT 1 FROM core.geolocation AS g WHERE g.zip_code_prefix = c.customer_zip_code_prefix)
UNION ALL
SELECT 'seller zip code prefixes without geolocation', COUNT(DISTINCT s.seller_zip_code_prefix) FROM core.sellers AS s WHERE NOT EXISTS (SELECT 1 FROM core.geolocation AS g WHERE g.zip_code_prefix = s.seller_zip_code_prefix);
