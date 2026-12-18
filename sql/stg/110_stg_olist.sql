-- 110_stg_olist.sql
-- Olist staging tables (story A-05). Re-runnable.
-- Rule of the stg schema: one table per source file, columns named exactly as in
-- the CSV (including the source's spelling mistakes) and everything as text.
-- Typing and cleaning happen in the core schema (story T-01).

IF OBJECT_ID('stg.olist_customers', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_customers (
        customer_id                      NVARCHAR(255) NULL,
        customer_unique_id               NVARCHAR(255) NULL,
        customer_zip_code_prefix         NVARCHAR(255) NULL,
        customer_city                    NVARCHAR(255) NULL,
        customer_state                   NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_customers_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_geolocation', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_geolocation (
        geolocation_zip_code_prefix      NVARCHAR(255) NULL,
        geolocation_lat                  NVARCHAR(255) NULL,
        geolocation_lng                  NVARCHAR(255) NULL,
        geolocation_city                 NVARCHAR(255) NULL,
        geolocation_state                NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_geolocation_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_order_items', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_order_items (
        order_id                         NVARCHAR(255) NULL,
        order_item_id                    NVARCHAR(255) NULL,
        product_id                       NVARCHAR(255) NULL,
        seller_id                        NVARCHAR(255) NULL,
        shipping_limit_date              NVARCHAR(255) NULL,
        price                            NVARCHAR(255) NULL,
        freight_value                    NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_order_items_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_order_payments', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_order_payments (
        order_id                         NVARCHAR(255) NULL,
        payment_sequential               NVARCHAR(255) NULL,
        payment_type                     NVARCHAR(255) NULL,
        payment_installments             NVARCHAR(255) NULL,
        payment_value                    NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_order_payments_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_order_reviews', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_order_reviews (
        review_id                        NVARCHAR(255) NULL,
        order_id                         NVARCHAR(255) NULL,
        review_score                     NVARCHAR(255) NULL,
        review_comment_title             NVARCHAR(255) NULL,
        review_comment_message           NVARCHAR(4000) NULL,
        review_creation_date             NVARCHAR(255) NULL,
        review_answer_timestamp          NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_order_reviews_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_orders', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_orders (
        order_id                         NVARCHAR(255) NULL,
        customer_id                      NVARCHAR(255) NULL,
        order_status                     NVARCHAR(255) NULL,
        order_purchase_timestamp         NVARCHAR(255) NULL,
        order_approved_at                NVARCHAR(255) NULL,
        order_delivered_carrier_date     NVARCHAR(255) NULL,
        order_delivered_customer_date    NVARCHAR(255) NULL,
        order_estimated_delivery_date    NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_orders_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_products', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_products (
        product_id                       NVARCHAR(255) NULL,
        product_category_name            NVARCHAR(255) NULL,
        product_name_lenght              NVARCHAR(255) NULL,
        product_description_lenght       NVARCHAR(255) NULL,
        product_photos_qty               NVARCHAR(255) NULL,
        product_weight_g                 NVARCHAR(255) NULL,
        product_length_cm                NVARCHAR(255) NULL,
        product_height_cm                NVARCHAR(255) NULL,
        product_width_cm                 NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_products_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_sellers', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_sellers (
        seller_id                        NVARCHAR(255) NULL,
        seller_zip_code_prefix           NVARCHAR(255) NULL,
        seller_city                      NVARCHAR(255) NULL,
        seller_state                     NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_sellers_load DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('stg.olist_category_translation', 'U') IS NULL
BEGIN
    CREATE TABLE stg.olist_category_translation (
        product_category_name            NVARCHAR(255) NULL,
        product_category_name_english    NVARCHAR(255) NULL,
        _source_file                     NVARCHAR(400)  NULL,
        _load_date                       DATETIME2(0)   NOT NULL CONSTRAINT DF_olist_category_translation_load DEFAULT (SYSUTCDATETIME())
    );
END
GO
