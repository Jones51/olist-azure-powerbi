-- 210_core_procedures.sql
-- Procedures that load the core schema from stg (story T-01).
-- Re-runnable (CREATE OR ALTER). Each procedure deletes and reloads its table
-- inside a transaction: if anything fails, the table stays as it was.
--
-- Rules shared by every table:
--   1. Text: TRIM, and empty text becomes NULL.
--   2. Conversion with TRY_CONVERT: an invalid value becomes NULL. On a required
--      column the load fails instead of storing wrong data.
--   3. Rows without a key are dropped.
--   4. Repeated key: one row is kept, the one with the latest _load_date.
--   5. DELETE instead of TRUNCATE, so Data Factory can run it with EXECUTE
--      permission only (story T-06).
--
-- To run everything: EXEC core.usp_load_all;

CREATE OR ALTER PROCEDURE core.usp_log_load
    @table_name VARCHAR(60), @stg_rows INT, @core_rows INT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO core.load_log (table_name, stg_rows, core_rows)
    VALUES (@table_name, @stg_rows, @core_rows);
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_customers
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_customers), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.customers;
        WITH base AS (
            SELECT
                NULLIF(TRIM(customer_id), '')         AS customer_id,
                NULLIF(TRIM(customer_unique_id), '')  AS customer_unique_id,
                NULLIF(TRIM(customer_zip_code_prefix), '') AS zip,
                NULLIF(TRIM(customer_city), '')       AS city,
                NULLIF(TRIM(customer_state), '')      AS state_code,
                _load_date
            FROM stg.olist_customers
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE customer_id IS NOT NULL
        )
        INSERT INTO core.customers (customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state)
        SELECT customer_id, customer_unique_id,
               RIGHT('00000' + zip, 5),           -- zip code prefix always with 5 digits
               LOWER(city), UPPER(LEFT(state_code, 2))
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'customers', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_sellers
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_sellers), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.sellers;
        WITH base AS (
            SELECT
                NULLIF(TRIM(seller_id), '')               AS seller_id,
                NULLIF(TRIM(seller_zip_code_prefix), '')  AS zip,
                NULLIF(TRIM(seller_city), '')             AS city,
                NULLIF(TRIM(seller_state), '')            AS state_code,
                _load_date
            FROM stg.olist_sellers
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY seller_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE seller_id IS NOT NULL
        )
        INSERT INTO core.sellers (seller_id, seller_zip_code_prefix, seller_city, seller_state)
        SELECT seller_id, RIGHT('00000' + zip, 5), LOWER(city), UPPER(LEFT(state_code, 2))
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'sellers', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_geolocation
AS
BEGIN
    -- From about 1 million points down to one row per zip code prefix.
    -- Coordinates: average of the points inside the bounding box of Brazil
    --   (latitude between -33.75 and 5.27; longitude between -73.99 and -34.79).
    --   Points outside it are source errors and are left out of the average. If a
    --   prefix only has points outside, its coordinates stay NULL.
    -- City and state: the most frequent combination for the prefix.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_geolocation), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.geolocation;
        WITH base AS (
            SELECT
                RIGHT('00000' + NULLIF(TRIM(geolocation_zip_code_prefix), ''), 5) AS zip,
                TRY_CONVERT(FLOAT, geolocation_lat)  AS lat,
                TRY_CONVERT(FLOAT, geolocation_lng)  AS lng,
                LOWER(NULLIF(TRIM(geolocation_city), ''))            AS city,
                UPPER(LEFT(NULLIF(TRIM(geolocation_state), ''), 2))  AS state_code
            FROM stg.olist_geolocation
        ), coords AS (
            SELECT zip,
                   COUNT(*) AS source_points,
                   AVG(CASE WHEN lat BETWEEN -33.75 AND 5.27 AND lng BETWEEN -73.99 AND -34.79 THEN lat END) AS lat,
                   AVG(CASE WHEN lat BETWEEN -33.75 AND 5.27 AND lng BETWEEN -73.99 AND -34.79 THEN lng END) AS lng
            FROM base WHERE zip IS NOT NULL
            GROUP BY zip
        ), city_rank AS (
            SELECT zip, city, state_code,
                   ROW_NUMBER() OVER (PARTITION BY zip ORDER BY COUNT(*) DESC, city, state_code) AS rn
            FROM base WHERE zip IS NOT NULL
            GROUP BY zip, city, state_code
        )
        INSERT INTO core.geolocation (zip_code_prefix, latitude, longitude, city, state, source_points)
        SELECT c.zip, CONVERT(DECIMAL(9,6), c.lat), CONVERT(DECIMAL(9,6), c.lng), ci.city, ci.state_code, c.source_points
        FROM coords AS c
        JOIN city_rank AS ci ON ci.zip = c.zip AND ci.rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'geolocation', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_category_translation
AS
BEGIN
    -- The source translates 71 categories, but products use 73.
    -- The two missing ones are added here with is_manual = 1.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_category_translation), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.category_translation;
        WITH base AS (
            SELECT
                LOWER(NULLIF(TRIM(product_category_name), ''))          AS name_pt,
                LOWER(NULLIF(TRIM(product_category_name_english), ''))  AS name_en,
                _load_date
            FROM stg.olist_category_translation
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY name_pt ORDER BY _load_date DESC) AS rn
            FROM base WHERE name_pt IS NOT NULL
        )
        INSERT INTO core.category_translation (product_category_name, product_category_name_english, is_manual)
        SELECT name_pt, name_en, 0 FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;

        INSERT INTO core.category_translation (product_category_name, product_category_name_english, is_manual)
        SELECT m.name_pt, m.name_en, 1
        FROM (VALUES
            ('pc_gamer', 'pc_gamer'),
            ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers')
        ) AS m (name_pt, name_en)
        WHERE NOT EXISTS (SELECT 1 FROM core.category_translation AS t WHERE t.product_category_name = m.name_pt);
        SET @core = @core + @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'category_translation', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_products
AS
BEGIN
    -- Fixes the source spelling: lenght -> length.
    -- Products without a category (610 in the source) keep category NULL. The
    -- "no category" label is a decision of the gold layer.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_products), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.products;
        WITH base AS (
            SELECT
                NULLIF(TRIM(product_id), '') AS product_id,
                LOWER(NULLIF(TRIM(product_category_name), '')) AS category,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_name_lenght))        AS name_length,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_description_lenght)) AS description_length,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_photos_qty))         AS photos_qty,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_weight_g))           AS weight_g,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_length_cm))          AS length_cm,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_height_cm))          AS height_cm,
                TRY_CONVERT(INT, TRY_CONVERT(FLOAT, product_width_cm))           AS width_cm,
                _load_date
            FROM stg.olist_products
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY product_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE product_id IS NOT NULL
        )
        INSERT INTO core.products (product_id, product_category_name, product_name_length, product_description_length,
                                   product_photos_qty, product_weight_g, product_length_cm, product_height_cm, product_width_cm)
        SELECT product_id, category, name_length, description_length, photos_qty, weight_g, length_cm, height_cm, width_cm
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'products', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_orders
AS
BEGIN
    -- Dates come as YYYY-MM-DD HH:MM:SS (style 120). Date-and-time columns now
    -- end in _at. The estimated delivery is a date only.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_orders), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.orders;
        WITH base AS (
            SELECT
                NULLIF(TRIM(order_id), '')     AS order_id,
                NULLIF(TRIM(customer_id), '')  AS customer_id,
                LOWER(NULLIF(TRIM(order_status), '')) AS order_status,
                TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(order_purchase_timestamp), ''), 120)       AS purchase_at,
                TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(order_approved_at), ''), 120)              AS approved_at,
                TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(order_delivered_carrier_date), ''), 120)   AS carrier_at,
                TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(order_delivered_customer_date), ''), 120)  AS customer_at,
                TRY_CONVERT(DATE, TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(order_estimated_delivery_date), ''), 120)) AS estimated_date,
                _load_date
            FROM stg.olist_orders
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE order_id IS NOT NULL
        )
        INSERT INTO core.orders (order_id, customer_id, order_status, order_purchase_at, order_approved_at,
                                 order_delivered_carrier_at, order_delivered_customer_at, order_estimated_delivery_date)
        SELECT order_id, customer_id, order_status, purchase_at, approved_at, carrier_at, customer_at, estimated_date
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'orders', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_order_items
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_order_items), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.order_items;
        WITH base AS (
            SELECT
                NULLIF(TRIM(order_id), '')    AS order_id,
                TRY_CONVERT(SMALLINT, order_item_id) AS order_item_id,
                NULLIF(TRIM(product_id), '')  AS product_id,
                NULLIF(TRIM(seller_id), '')   AS seller_id,
                TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(shipping_limit_date), ''), 120) AS shipping_limit_at,
                TRY_CONVERT(DECIMAL(10,2), price)          AS price,
                TRY_CONVERT(DECIMAL(10,2), freight_value)  AS freight_value,
                _load_date
            FROM stg.olist_order_items
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id, order_item_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE order_id IS NOT NULL AND order_item_id IS NOT NULL
        )
        INSERT INTO core.order_items (order_id, order_item_id, product_id, seller_id, shipping_limit_at, price, freight_value)
        SELECT order_id, order_item_id, product_id, seller_id, shipping_limit_at, price, freight_value
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'order_items', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_order_payments
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_order_payments), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.order_payments;
        WITH base AS (
            SELECT
                NULLIF(TRIM(order_id), '') AS order_id,
                TRY_CONVERT(SMALLINT, payment_sequential)    AS payment_sequential,
                LOWER(NULLIF(TRIM(payment_type), ''))        AS payment_type,
                TRY_CONVERT(SMALLINT, payment_installments)  AS payment_installments,
                TRY_CONVERT(DECIMAL(10,2), payment_value)    AS payment_value,
                _load_date
            FROM stg.olist_order_payments
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id, payment_sequential ORDER BY _load_date DESC) AS rn
            FROM base WHERE order_id IS NOT NULL AND payment_sequential IS NOT NULL
        )
        INSERT INTO core.order_payments (order_id, payment_sequential, payment_type, payment_installments, payment_value)
        SELECT order_id, payment_sequential, payment_type, payment_installments, payment_value
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'order_payments', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_order_reviews
AS
BEGIN
    -- Key: (review_id, order_id). The source has 98,410 distinct review_id in
    -- 99,224 rows, because one review can cover more than one order.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_order_reviews), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.order_reviews;
        WITH base AS (
            SELECT
                NULLIF(TRIM(review_id), '') AS review_id,
                NULLIF(TRIM(order_id), '')  AS order_id,
                TRY_CONVERT(TINYINT, review_score) AS review_score,
                NULLIF(TRIM(review_comment_title), '')    AS title,
                NULLIF(TRIM(review_comment_message), '')  AS message,
                TRY_CONVERT(DATE, TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(review_creation_date), ''), 120)) AS created_date,
                TRY_CONVERT(DATETIME2(0), NULLIF(TRIM(review_answer_timestamp), ''), 120) AS answered_at,
                _load_date
            FROM stg.olist_order_reviews
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY review_id, order_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE review_id IS NOT NULL AND order_id IS NOT NULL
        )
        INSERT INTO core.order_reviews (review_id, order_id, review_score, review_comment_title, review_comment_message,
                                        review_created_date, review_answered_at)
        SELECT review_id, order_id, review_score, LEFT(title, 100), message, created_date, answered_at
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'order_reviews', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_bcb_sgs
AS
BEGIN
    -- The Central Bank API returns dates as DD/MM/YYYY (style 103) and values
    -- with a decimal point. [data] and [valor] are the API's own field names.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.bcb_sgs), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.bcb_sgs;
        WITH base AS (
            SELECT
                TRY_CONVERT(INT, series_code)                           AS series_code,
                TRY_CONVERT(DATE, NULLIF(TRIM([data]), ''), 103)        AS reference_date,
                TRY_CONVERT(DECIMAL(18,6), NULLIF(TRIM([valor]), ''))   AS series_value,
                _load_date
            FROM stg.bcb_sgs
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY series_code, reference_date ORDER BY _load_date DESC) AS rn
            FROM base WHERE series_code IS NOT NULL AND reference_date IS NOT NULL
        )
        INSERT INTO core.bcb_sgs (series_code, reference_date, series_value)
        SELECT series_code, reference_date, series_value
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_log_load 'bcb_sgs', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_load_all
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @started_at DATETIME2(0) = SYSUTCDATETIME();

    EXEC core.usp_load_customers;
    EXEC core.usp_load_sellers;
    EXEC core.usp_load_geolocation;
    EXEC core.usp_load_category_translation;
    EXEC core.usp_load_products;
    EXEC core.usp_load_orders;
    EXEC core.usp_load_order_items;
    EXEC core.usp_load_order_payments;
    EXEC core.usp_load_order_reviews;
    EXEC core.usp_load_bcb_sgs;

    -- Summary of this run.
    SELECT table_name, stg_rows, core_rows, stg_rows - core_rows AS difference, executed_at
    FROM core.load_log
    WHERE executed_at >= @started_at
    ORDER BY load_log_id;
END
GO
