-- 920_check_gold.sql
-- Checks the gold schema (T-03, T-04, T-05). Expected: the difference column is
-- zero on every row. Expected values come from the CSV files (2026-12-16) and are
-- the same ones already checked in core: this is the reconciliation asked for in
-- story T-04.

SELECT check_name, expected, actual, actual - expected AS difference
FROM (
    -- 1. Dimensions: one row per entity.
    SELECT 'dim_date (days from 2016 to 2018)' AS check_name, CAST(1096 AS DECIMAL(18,4)) AS expected, CAST((SELECT COUNT(*) FROM gold.dim_date) AS DECIMAL(18,4)) AS actual
    UNION ALL SELECT 'dim_customer (unique customers)', 96096, (SELECT COUNT(*) FROM gold.dim_customer)
    UNION ALL SELECT 'dim_product', 32951, (SELECT COUNT(*) FROM gold.dim_product)
    UNION ALL SELECT 'dim_seller', 3095, (SELECT COUNT(*) FROM gold.dim_seller)
    UNION ALL SELECT 'dim_geography (19,015 + 162 from customer/seller records)', 19177, (SELECT COUNT(*) FROM gold.dim_geography)
    UNION ALL SELECT 'dim_product without category', 610, (SELECT COUNT(*) FROM gold.dim_product WHERE category = 'no category')
    UNION ALL SELECT 'dim_geography without region', 0, (SELECT COUNT(*) FROM gold.dim_geography WHERE region IS NULL)
    UNION ALL SELECT 'sum of order_count in dim_customer', 99441, (SELECT SUM(order_count) FROM gold.dim_customer)
    -- 2. Facts: grain.
    UNION ALL SELECT 'fact_orders', 99441, (SELECT COUNT(*) FROM gold.fact_orders)
    UNION ALL SELECT 'fact_order_items', 112650, (SELECT COUNT(*) FROM gold.fact_order_items)
    UNION ALL SELECT 'fact_payments', 103886, (SELECT COUNT(*) FROM gold.fact_payments)
    UNION ALL SELECT 'fact_reviews', 99224, (SELECT COUNT(*) FROM gold.fact_reviews)
    -- 3. Amount reconciliation with core.
    UNION ALL SELECT 'product revenue (items)', 13591643.70, (SELECT SUM(product_amount) FROM gold.fact_order_items)
    UNION ALL SELECT 'freight (items)', 2251909.54, (SELECT SUM(freight_amount) FROM gold.fact_order_items)
    UNION ALL SELECT 'payments', 16008872.12, (SELECT SUM(payment_amount) FROM gold.fact_payments)
    UNION ALL SELECT 'product revenue (orders)', 13591643.70, (SELECT SUM(product_amount) FROM gold.fact_orders)
    UNION ALL SELECT 'freight (orders)', 2251909.54, (SELECT SUM(freight_amount) FROM gold.fact_orders)
    UNION ALL SELECT 'paid amount (orders)', 16008872.12, (SELECT SUM(paid_amount) FROM gold.fact_orders)
    UNION ALL SELECT 'items summed on orders', 112650, (SELECT SUM(item_count) FROM gold.fact_orders)
    -- 4. Delivery.
    UNION ALL SELECT 'orders with a delivery date', 96476, (SELECT COUNT(*) FROM gold.fact_orders WHERE is_delivered = 1)
    UNION ALL SELECT 'orders delivered late', 6535, (SELECT COUNT(*) FROM gold.fact_orders WHERE is_late = 1)
    UNION ALL SELECT 'orders in the late delay bands', 6535, (SELECT COUNT(*) FROM gold.fact_orders WHERE delay_band_order >= 2)
    UNION ALL SELECT 'orders in the not delivered band', 2965, (SELECT COUNT(*) FROM gold.fact_orders WHERE delay_band_order = 0)
    UNION ALL SELECT 'sum of days to deliver', 1205693, (SELECT SUM(days_to_deliver) FROM gold.fact_orders)
    UNION ALL SELECT 'orders without items', 775, (SELECT COUNT(*) FROM gold.fact_orders WHERE item_count = 0)
    UNION ALL SELECT 'reviews with score 5', 57328, (SELECT COUNT(*) FROM gold.fact_reviews WHERE review_score = 5)
    -- 5. Keys: every fact row finds its dimension. Zero expected.
    UNION ALL SELECT 'items without date in dim_date', 0, (SELECT COUNT(*) FROM gold.fact_order_items AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_date AS d WHERE d.date_key = f.purchase_date_key))
    UNION ALL SELECT 'orders without date in dim_date', 0, (SELECT COUNT(*) FROM gold.fact_orders AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_date AS d WHERE d.date_key = f.purchase_date_key))
    UNION ALL SELECT 'reviews without date in dim_date', 0, (SELECT COUNT(*) FROM gold.fact_reviews AS f WHERE f.review_date_key IS NULL OR NOT EXISTS (SELECT 1 FROM gold.dim_date AS d WHERE d.date_key = f.review_date_key))
    UNION ALL SELECT 'items without customer', 0, (SELECT COUNT(*) FROM gold.fact_order_items AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_customer AS d WHERE d.customer_key = f.customer_key))
    UNION ALL SELECT 'items without product', 0, (SELECT COUNT(*) FROM gold.fact_order_items AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_product AS d WHERE d.product_key = f.product_key))
    UNION ALL SELECT 'items without seller', 0, (SELECT COUNT(*) FROM gold.fact_order_items AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_seller AS d WHERE d.seller_key = f.seller_key))
    UNION ALL SELECT 'items without geography', 0, (SELECT COUNT(*) FROM gold.fact_order_items AS f WHERE NOT EXISTS (SELECT 1 FROM gold.dim_geography AS d WHERE d.geography_key = f.geography_key))
    -- 5b. order_key: one integer per order, the same in the four facts.
    UNION ALL SELECT 'distinct order_key in fact_orders', 99441, (SELECT COUNT(DISTINCT order_key) FROM gold.fact_orders)
    UNION ALL SELECT 'highest order_key', 99441, (SELECT MAX(order_key) FROM gold.fact_orders)
    UNION ALL SELECT 'items with an order_key different from the order', 0, (SELECT COUNT(*) FROM gold.fact_order_items AS f WHERE NOT EXISTS (SELECT 1 FROM gold.fact_orders AS o WHERE o.order_id = f.order_id AND o.order_key = f.order_key))
    UNION ALL SELECT 'payments with an order_key different from the order', 0, (SELECT COUNT(*) FROM gold.fact_payments AS f WHERE NOT EXISTS (SELECT 1 FROM gold.fact_orders AS o WHERE o.order_id = f.order_id AND o.order_key = f.order_key))
    UNION ALL SELECT 'reviews with an order_key different from the order', 0, (SELECT COUNT(*) FROM gold.fact_reviews AS f WHERE NOT EXISTS (SELECT 1 FROM gold.fact_orders AS o WHERE o.order_id = f.order_id AND o.order_key = f.order_key))
    UNION ALL SELECT 'orders with items, counted by order_key', 98666, (SELECT COUNT(DISTINCT order_key) FROM gold.fact_order_items)
    -- 6. Indicators: one row per month, all filled.
    UNION ALL SELECT 'monthly_indicators (months)', 36, (SELECT COUNT(*) FROM gold.monthly_indicators)
    UNION ALL SELECT 'months without IPCA or USD', 0, (SELECT COUNT(*) FROM gold.monthly_indicators WHERE ipca_monthly_pct IS NULL OR ipca_index IS NULL OR usd_avg IS NULL OR usd_month_end IS NULL)
    UNION ALL SELECT 'IPCA of Jan 2016 (%)', 1.27, (SELECT ipca_monthly_pct FROM gold.monthly_indicators WHERE year_month = '2016-01')
    UNION ALL SELECT 'IPCA of Dec 2018 (%)', 0.15, (SELECT ipca_monthly_pct FROM gold.monthly_indicators WHERE year_month = '2018-12')
    UNION ALL SELECT 'USD at the end of Dec 2018', 3.8748, (SELECT usd_month_end FROM gold.monthly_indicators WHERE year_month = '2018-12')
) AS v;

-- 7. To look at: indicators of the first, a middle and the last month.
--    The IPCA index starts at 101.27 (Jan 2016) and ends at 113.52, which is the
--    accumulated inflation from 2016 to 2018 (about 13.5%).
SELECT year_month, ipca_monthly_pct, ipca_index, usd_avg, usd_month_end
FROM gold.monthly_indicators
WHERE year_month IN ('2016-01', '2017-06', '2018-12')
ORDER BY year_month;

-- 8. To look at: revenue per year, read the way Power BI will read it (fact + dim_date).
--    Expected: 2016 = 49,785.92; 2017 = 6,155,806.98; 2018 = 7,386,050.80.
SELECT d.year_number, COUNT(DISTINCT f.order_id) AS orders, SUM(f.product_amount) AS product_revenue
FROM gold.fact_order_items AS f
JOIN gold.dim_date AS d ON d.date_key = f.purchase_date_key
GROUP BY d.year_number
ORDER BY d.year_number;
