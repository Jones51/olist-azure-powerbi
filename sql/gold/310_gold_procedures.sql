-- 310_gold_procedures.sql
-- Procedures that load the gold schema from core (T-03, T-04, T-05).
-- Re-runnable (CREATE OR ALTER). Same pattern as core: each procedure deletes
-- and reloads its table inside a transaction.
--
-- Surrogate keys (_key): integers generated with ROW_NUMBER over the source key,
-- in order. As long as the source does not change, the keys come out the same on
-- every load. Dimensions and facts are always reloaded together, so they stay
-- consistent.
--
-- To run everything: EXEC gold.usp_load_all;

CREATE OR ALTER FUNCTION gold.fn_region (@state CHAR(2))
RETURNS VARCHAR(15)
AS
BEGIN
    -- The five official regions of Brazil, from the state code.
    RETURN CASE
        WHEN @state IN ('AC','AP','AM','PA','RO','RR','TO')                THEN 'North'
        WHEN @state IN ('AL','BA','CE','MA','PB','PE','PI','RN','SE')      THEN 'Northeast'
        WHEN @state IN ('DF','GO','MT','MS')                               THEN 'Central-West'
        WHEN @state IN ('ES','MG','RJ','SP')                               THEN 'Southeast'
        WHEN @state IN ('PR','RS','SC')                                    THEN 'South'
    END;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_dim_date
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_date;
        WITH n AS (
            SELECT TOP (DATEDIFF(DAY, '2016-01-01', '2018-12-31') + 1)
                   ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
            FROM sys.all_objects AS a CROSS JOIN sys.all_objects AS b
        ), d AS (
            SELECT DATEADD(DAY, i, CONVERT(DATE, '2016-01-01')) AS dt FROM n
        ), s AS (
            -- 1 = Monday ... 7 = Sunday, independent of the session language settings
            SELECT dt, (DATEDIFF(DAY, '1900-01-01', dt) % 7) + 1 AS dow FROM d
        )
        INSERT INTO gold.dim_date (date_key, full_date, year_number, quarter_number, month_number, month_name,
                                   year_month, day_of_month, day_of_week, day_name, is_weekend)
        SELECT YEAR(dt) * 10000 + MONTH(dt) * 100 + DAY(dt),
               dt, YEAR(dt), DATEPART(QUARTER, dt), MONTH(dt),
               CHOOSE(MONTH(dt), 'January','February','March','April','May','June','July','August','September','October','November','December'),
               CONVERT(CHAR(7), dt, 126),
               DAY(dt), dow,
               CHOOSE(dow, 'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'),
               CASE WHEN dow >= 6 THEN 1 ELSE 0 END
        FROM s;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_dim_geography
AS
BEGIN
    -- Base: core.geolocation. Zip code prefixes that appear on customers or
    -- sellers but not in the geolocation data (162 in the source) are added with
    -- the city and state of the customer/seller record and no coordinates, so no
    -- fact row is left without a key.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_geography;
        WITH registered AS (
            SELECT customer_zip_code_prefix AS zip, customer_city AS city, customer_state AS state_code FROM core.customers
            UNION ALL
            SELECT seller_zip_code_prefix, seller_city, seller_state FROM core.sellers
        ), registered_rank AS (
            SELECT zip, city, state_code,
                   ROW_NUMBER() OVER (PARTITION BY zip ORDER BY COUNT(*) DESC, city, state_code) AS rn
            FROM registered WHERE zip IS NOT NULL
            GROUP BY zip, city, state_code
        ), all_zips AS (
            SELECT zip_code_prefix AS zip, city, state AS state_code, latitude, longitude FROM core.geolocation
            UNION ALL
            SELECT r.zip, r.city, r.state_code, NULL, NULL
            FROM registered_rank AS r
            WHERE r.rn = 1 AND NOT EXISTS (SELECT 1 FROM core.geolocation AS g WHERE g.zip_code_prefix = r.zip)
        )
        INSERT INTO gold.dim_geography (geography_key, zip_code_prefix, city, state, region, latitude, longitude)
        SELECT ROW_NUMBER() OVER (ORDER BY zip), zip, city, state_code, gold.fn_region(state_code), latitude, longitude
        FROM all_zips;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_dim_customer
AS
BEGIN
    -- One row per customer_unique_id. The address is the one of the latest order.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_customer;
        WITH customer_orders AS (
            SELECT c.customer_unique_id, c.customer_zip_code_prefix, c.customer_city, c.customer_state, o.order_purchase_at,
                   ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id ORDER BY o.order_purchase_at DESC, c.customer_id) AS rn,
                   COUNT(o.order_id) OVER (PARTITION BY c.customer_unique_id) AS order_count,
                   MIN(o.order_purchase_at) OVER (PARTITION BY c.customer_unique_id) AS first_purchase_at
            FROM core.customers AS c
            LEFT JOIN core.orders AS o ON o.customer_id = c.customer_id
        )
        INSERT INTO gold.dim_customer (customer_key, customer_unique_id, zip_code_prefix, city, state, region, first_purchase_date, order_count)
        SELECT ROW_NUMBER() OVER (ORDER BY customer_unique_id), customer_unique_id,
               customer_zip_code_prefix, customer_city, customer_state, gold.fn_region(customer_state),
               CONVERT(DATE, first_purchase_at), order_count
        FROM customer_orders WHERE rn = 1;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_dim_product
AS
BEGIN
    -- category is the English name from the translation table; category_pt keeps
    -- the original. Underscores become spaces.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_product;
        INSERT INTO gold.dim_product (product_key, product_id, category, category_pt, weight_g,
                                      length_cm, height_cm, width_cm, volume_cm3, photo_count)
        SELECT ROW_NUMBER() OVER (ORDER BY p.product_id), p.product_id,
               COALESCE(REPLACE(t.product_category_name_english, '_', ' '), 'no category'),
               COALESCE(REPLACE(p.product_category_name, '_', ' '), 'sem categoria'),
               p.product_weight_g, p.product_length_cm, p.product_height_cm, p.product_width_cm,
               p.product_length_cm * p.product_height_cm * p.product_width_cm,
               p.product_photos_qty
        FROM core.products AS p
        LEFT JOIN core.category_translation AS t ON t.product_category_name = p.product_category_name;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_dim_seller
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_seller;
        INSERT INTO gold.dim_seller (seller_key, seller_id, zip_code_prefix, city, state, region, latitude, longitude)
        SELECT ROW_NUMBER() OVER (ORDER BY s.seller_id), s.seller_id,
               s.seller_zip_code_prefix, s.seller_city, s.seller_state, gold.fn_region(s.seller_state),
               g.latitude, g.longitude
        FROM core.sellers AS s
        LEFT JOIN core.geolocation AS g ON g.zip_code_prefix = s.seller_zip_code_prefix;
    COMMIT;
END
GO

CREATE OR ALTER VIEW gold.vw_order_keys
AS
    -- Helper for the fact loads: the date, customer and geography keys of each order.
    -- order_key is an integer surrogate of order_id (a 32-character text). It is the
    -- same in the four fact tables and is what the semantic model loads, because a
    -- high-cardinality text column is the most expensive thing to keep in memory.
    SELECT o.order_id, ROW_NUMBER() OVER (ORDER BY o.order_id) AS order_key, o.order_status,
           YEAR(o.order_purchase_at) * 10000 + MONTH(o.order_purchase_at) * 100 + DAY(o.order_purchase_at) AS purchase_date_key,
           dc.customer_key, dg.geography_key
    FROM core.orders AS o
    JOIN core.customers     AS c  ON c.customer_id = o.customer_id
    JOIN gold.dim_customer  AS dc ON dc.customer_unique_id = c.customer_unique_id
    JOIN gold.dim_geography AS dg ON dg.zip_code_prefix = c.customer_zip_code_prefix;
GO

CREATE OR ALTER PROCEDURE gold.usp_load_fact_orders
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fact_orders;
        WITH items AS (
            SELECT order_id, COUNT(*) AS item_count, SUM(price) AS product_amount, SUM(freight_value) AS freight_amount
            FROM core.order_items GROUP BY order_id
        ), payments AS (
            SELECT order_id, SUM(payment_value) AS paid_amount FROM core.order_payments GROUP BY order_id
        )
        INSERT INTO gold.fact_orders (order_id, order_key, purchase_date_key, customer_key, geography_key, order_status, is_delivered,
                                      delivered_date, estimated_delivery_date, days_to_deliver, days_late, is_late,
                                      item_count, product_amount, freight_amount, paid_amount)
        SELECT o.order_id, k.order_key, k.purchase_date_key, k.customer_key, k.geography_key, o.order_status,
               CASE WHEN o.order_delivered_customer_at IS NOT NULL THEN 1 ELSE 0 END,
               CONVERT(DATE, o.order_delivered_customer_at),
               o.order_estimated_delivery_date,
               DATEDIFF(DAY, o.order_purchase_at, o.order_delivered_customer_at),
               DATEDIFF(DAY, o.order_estimated_delivery_date, CONVERT(DATE, o.order_delivered_customer_at)),
               CASE WHEN o.order_delivered_customer_at IS NULL THEN NULL
                    WHEN CONVERT(DATE, o.order_delivered_customer_at) > o.order_estimated_delivery_date THEN 1 ELSE 0 END,
               COALESCE(i.item_count, 0), COALESCE(i.product_amount, 0), COALESCE(i.freight_amount, 0), COALESCE(p.paid_amount, 0)
        FROM core.orders AS o
        JOIN gold.vw_order_keys AS k ON k.order_id = o.order_id
        LEFT JOIN items    AS i ON i.order_id = o.order_id
        LEFT JOIN payments AS p ON p.order_id = o.order_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_fact_order_items
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fact_order_items;
        INSERT INTO gold.fact_order_items (order_id, order_key, order_item_number, purchase_date_key, customer_key, geography_key,
                                           product_key, seller_key, order_status, product_amount, freight_amount)
        SELECT i.order_id, k.order_key, i.order_item_id, k.purchase_date_key, k.customer_key, k.geography_key,
               dp.product_key, ds.seller_key, k.order_status, i.price, i.freight_value
        FROM core.order_items AS i
        JOIN gold.vw_order_keys AS k  ON k.order_id = i.order_id
        JOIN gold.dim_product   AS dp ON dp.product_id = i.product_id
        JOIN gold.dim_seller    AS ds ON ds.seller_id = i.seller_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_fact_payments
AS
BEGIN
    -- payment_type keeps the source values with spaces instead of underscores:
    -- credit card, debit card, boleto (a Brazilian bank slip), voucher, not defined.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fact_payments;
        INSERT INTO gold.fact_payments (order_id, order_key, payment_sequence, purchase_date_key, customer_key, geography_key,
                                        payment_type, installments, payment_amount)
        SELECT p.order_id, k.order_key, p.payment_sequential, k.purchase_date_key, k.customer_key, k.geography_key,
               COALESCE(REPLACE(p.payment_type, '_', ' '), 'not defined'),
               p.payment_installments, p.payment_value
        FROM core.order_payments AS p
        JOIN gold.vw_order_keys AS k ON k.order_id = p.order_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_fact_reviews
AS
BEGIN
    -- The comment text is not brought to gold: the model stays light and the
    -- report only uses the score and whether a comment exists.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fact_reviews;
        INSERT INTO gold.fact_reviews (review_id, order_id, order_key, review_date_key, purchase_date_key, customer_key, geography_key,
                                       review_score, has_comment, hours_to_answer)
        SELECT r.review_id, r.order_id, k.order_key,
               YEAR(r.review_created_date) * 10000 + MONTH(r.review_created_date) * 100 + DAY(r.review_created_date),
               k.purchase_date_key, k.customer_key, k.geography_key,
               r.review_score,
               CASE WHEN r.review_comment_message IS NOT NULL THEN 1 ELSE 0 END,
               DATEDIFF(HOUR, CONVERT(DATETIME2(0), r.review_created_date), r.review_answered_at)
        FROM core.order_reviews AS r
        JOIN gold.vw_order_keys AS k ON k.order_id = r.order_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_monthly_indicators
AS
BEGIN
    -- IPCA (series 433): monthly change and accumulated index, base 100 in Dec 2015.
    --   The index multiplies (1 + rate/100) month after month. It allows amounts
    --   from different months to be compared at the same purchasing power.
    -- USD (series 1): average of the business days of the month and last value of the month.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.monthly_indicators;
        WITH months AS (
            SELECT year_month, MIN(date_key) AS date_key FROM gold.dim_date GROUP BY year_month
        ), ipca AS (
            SELECT CONVERT(CHAR(7), reference_date, 126) AS year_month,
                   series_value AS ipca_monthly_pct,
                   100 * EXP(SUM(LOG(1 + CONVERT(FLOAT, series_value) / 100)) OVER (ORDER BY reference_date)) AS ipca_index
            FROM core.bcb_sgs WHERE series_code = 433
        ), usd AS (
            SELECT CONVERT(CHAR(7), reference_date, 126) AS year_month, reference_date, series_value,
                   ROW_NUMBER() OVER (PARTITION BY CONVERT(CHAR(7), reference_date, 126) ORDER BY reference_date DESC) AS rn
            FROM core.bcb_sgs WHERE series_code = 1
        ), usd_month AS (
            SELECT year_month, AVG(series_value) AS usd_avg, MAX(CASE WHEN rn = 1 THEN series_value END) AS usd_month_end
            FROM usd GROUP BY year_month
        )
        INSERT INTO gold.monthly_indicators (year_month, date_key, ipca_monthly_pct, ipca_index, usd_avg, usd_month_end)
        SELECT m.year_month, m.date_key, i.ipca_monthly_pct, i.ipca_index, u.usd_avg, u.usd_month_end
        FROM months AS m
        LEFT JOIN ipca      AS i ON i.year_month = m.year_month
        LEFT JOIN usd_month AS u ON u.year_month = m.year_month;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_load_all
AS
BEGIN
    -- Order: dimensions, then facts (which depend on the keys), then indicators.
    SET NOCOUNT ON; SET XACT_ABORT ON;

    -- Facts are emptied first, so they never point to old keys while the
    -- dimensions are being reloaded.
    BEGIN TRANSACTION;
        DELETE FROM gold.fact_order_items;
        DELETE FROM gold.fact_payments;
        DELETE FROM gold.fact_reviews;
        DELETE FROM gold.fact_orders;
    COMMIT;

    EXEC gold.usp_load_dim_date;
    EXEC gold.usp_load_dim_geography;
    EXEC gold.usp_load_dim_customer;
    EXEC gold.usp_load_dim_product;
    EXEC gold.usp_load_dim_seller;
    EXEC gold.usp_load_fact_orders;
    EXEC gold.usp_load_fact_order_items;
    EXEC gold.usp_load_fact_payments;
    EXEC gold.usp_load_fact_reviews;
    EXEC gold.usp_load_monthly_indicators;

    SELECT t.name AS table_name, SUM(p.rows) AS row_count
    FROM sys.tables AS t
    JOIN sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
    WHERE t.schema_id = SCHEMA_ID('gold')
    GROUP BY t.name
    ORDER BY t.name;
END
GO
