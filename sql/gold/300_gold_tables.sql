-- 300_gold_tables.sql
-- Tables of the gold schema (stories T-03, T-04 and T-05). Re-runnable.
-- The gold schema is the star schema that Power BI imports.
-- Design and rules: docs/setup-transformacao-gold.md.
-- The tables are filled by the procedures in 310_gold_procedures.sql.

------------------------------------------------------------ DIMENSIONS

IF OBJECT_ID('gold.dim_date', 'U') IS NULL
BEGIN
    -- One row per day, from 2016-01-01 to 2018-12-31.
    CREATE TABLE gold.dim_date (
        date_key            INT           NOT NULL CONSTRAINT PK_gold_dim_date PRIMARY KEY,  -- YYYYMMDD
        full_date           DATE          NOT NULL,
        year_number         SMALLINT      NOT NULL,
        quarter_number      TINYINT       NOT NULL,
        month_number        TINYINT       NOT NULL,
        month_name          VARCHAR(10)   NOT NULL,
        year_month          CHAR(7)       NOT NULL,   -- YYYY-MM
        day_of_month        TINYINT       NOT NULL,
        day_of_week         TINYINT       NOT NULL,   -- 1 = Monday ... 7 = Sunday
        day_name            VARCHAR(10)   NOT NULL,
        is_weekend          BIT           NOT NULL
    );
END
GO

IF OBJECT_ID('gold.dim_geography', 'U') IS NULL
BEGIN
    -- One row per zip code prefix (5 digits).
    CREATE TABLE gold.dim_geography (
        geography_key       INT           NOT NULL CONSTRAINT PK_gold_dim_geography PRIMARY KEY,
        zip_code_prefix     CHAR(5)       NOT NULL CONSTRAINT UQ_gold_dim_geography_zip UNIQUE,
        city                NVARCHAR(100) NULL,
        state               CHAR(2)       NULL,
        region              VARCHAR(15)   NULL,
        latitude            DECIMAL(9,6)  NULL,
        longitude           DECIMAL(9,6)  NULL
    );
END
GO

IF OBJECT_ID('gold.dim_customer', 'U') IS NULL
BEGIN
    -- One row per unique customer (customer_unique_id), not per order.
    CREATE TABLE gold.dim_customer (
        customer_key        INT           NOT NULL CONSTRAINT PK_gold_dim_customer PRIMARY KEY,
        customer_unique_id  CHAR(32)      NOT NULL CONSTRAINT UQ_gold_dim_customer_id UNIQUE,
        zip_code_prefix     CHAR(5)       NULL,
        city                NVARCHAR(100) NULL,
        state               CHAR(2)       NULL,
        region              VARCHAR(15)   NULL,
        first_purchase_date DATE          NULL,
        order_count         INT           NOT NULL
    );
END
GO

IF OBJECT_ID('gold.dim_product', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_product (
        product_key         INT           NOT NULL CONSTRAINT PK_gold_dim_product PRIMARY KEY,
        product_id          CHAR(32)      NOT NULL CONSTRAINT UQ_gold_dim_product_id UNIQUE,
        category            VARCHAR(100)  NOT NULL,   -- English; 'no category' when the source has none
        category_pt         VARCHAR(100)  NOT NULL,   -- original Portuguese name from the source
        weight_g            INT           NULL,
        length_cm           INT           NULL,
        height_cm           INT           NULL,
        width_cm            INT           NULL,
        volume_cm3          INT           NULL,
        photo_count         INT           NULL
    );
END
GO

IF OBJECT_ID('gold.dim_seller', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_seller (
        seller_key          INT           NOT NULL CONSTRAINT PK_gold_dim_seller PRIMARY KEY,
        seller_id           CHAR(32)      NOT NULL CONSTRAINT UQ_gold_dim_seller_id UNIQUE,
        zip_code_prefix     CHAR(5)       NULL,
        city                NVARCHAR(100) NULL,
        state               CHAR(2)       NULL,
        region              VARCHAR(15)   NULL,
        latitude            DECIMAL(9,6)  NULL,
        longitude           DECIMAL(9,6)  NULL
    );
END
GO

------------------------------------------------------------ FACTS

IF OBJECT_ID('gold.fact_orders', 'U') IS NULL
BEGIN
    -- Grain: one row per order.
    CREATE TABLE gold.fact_orders (
        order_id                CHAR(32)      NOT NULL CONSTRAINT PK_gold_fact_orders PRIMARY KEY,
        order_key               INT           NOT NULL,   -- integer surrogate of order_id, used by the semantic model
        purchase_date_key       INT           NOT NULL,
        customer_key            INT           NOT NULL,
        geography_key           INT           NOT NULL,   -- customer location
        order_status            VARCHAR(20)   NOT NULL,
        is_delivered            BIT           NOT NULL,   -- has a delivery-to-customer date
        delivered_date          DATE          NULL,
        estimated_delivery_date DATE          NULL,
        days_to_deliver         INT           NULL,       -- from purchase to delivery
        days_late               INT           NULL,       -- positive = delivered after the estimate
        is_late                 BIT           NULL,
        item_count              INT           NOT NULL,
        product_amount          DECIMAL(12,2) NOT NULL,
        freight_amount          DECIMAL(12,2) NOT NULL,
        paid_amount             DECIMAL(12,2) NOT NULL,
        -- Delay band, computed from days_late (see migrations/002_add_delay_band.sql).
        delay_band AS CAST(CASE WHEN days_late IS NULL THEN 'Not delivered' WHEN days_late <= 0 THEN 'On time'
                                WHEN days_late <= 3 THEN '1 to 3 days late' WHEN days_late <= 7 THEN '4 to 7 days late'
                                ELSE 'More than 7 days late' END AS VARCHAR(25)) PERSISTED,
        delay_band_order AS CAST(CASE WHEN days_late IS NULL THEN 0 WHEN days_late <= 0 THEN 1 WHEN days_late <= 3 THEN 2
                                      WHEN days_late <= 7 THEN 3 ELSE 4 END AS TINYINT) PERSISTED
    );
END
GO

IF OBJECT_ID('gold.fact_order_items', 'U') IS NULL
BEGIN
    -- Grain: one row per order item. This is the revenue table.
    CREATE TABLE gold.fact_order_items (
        order_id                CHAR(32)      NOT NULL,
        order_key               INT           NOT NULL,
        order_item_number       SMALLINT      NOT NULL,
        purchase_date_key       INT           NOT NULL,
        customer_key            INT           NOT NULL,
        geography_key           INT           NOT NULL,   -- customer location
        product_key             INT           NOT NULL,
        seller_key              INT           NOT NULL,
        order_status            VARCHAR(20)   NOT NULL,
        product_amount          DECIMAL(10,2) NOT NULL,
        freight_amount          DECIMAL(10,2) NOT NULL,
        CONSTRAINT PK_gold_fact_order_items PRIMARY KEY (order_id, order_item_number)
    );
END
GO

IF OBJECT_ID('gold.fact_payments', 'U') IS NULL
BEGIN
    -- Grain: one row per payment of an order.
    CREATE TABLE gold.fact_payments (
        order_id                CHAR(32)      NOT NULL,
        order_key               INT           NOT NULL,
        payment_sequence        SMALLINT      NOT NULL,
        purchase_date_key       INT           NOT NULL,
        customer_key            INT           NOT NULL,
        geography_key           INT           NOT NULL,
        payment_type            VARCHAR(20)   NOT NULL,
        installments            SMALLINT      NULL,
        payment_amount          DECIMAL(10,2) NOT NULL,
        CONSTRAINT PK_gold_fact_payments PRIMARY KEY (order_id, payment_sequence)
    );
END
GO

IF OBJECT_ID('gold.fact_reviews', 'U') IS NULL
BEGIN
    -- Grain: one row per review of an order.
    CREATE TABLE gold.fact_reviews (
        review_id               CHAR(32)      NOT NULL,
        order_id                CHAR(32)      NOT NULL,
        order_key               INT           NOT NULL,
        review_date_key         INT           NULL,
        purchase_date_key       INT           NOT NULL,
        customer_key            INT           NOT NULL,
        geography_key           INT           NOT NULL,
        review_score            TINYINT       NOT NULL,
        has_comment             BIT           NOT NULL,
        hours_to_answer         INT           NULL,
        CONSTRAINT PK_gold_fact_reviews PRIMARY KEY (review_id, order_id)
    );
END
GO

------------------------------------------------------------ INDICATORS

IF OBJECT_ID('gold.monthly_indicators', 'U') IS NULL
BEGIN
    -- One row per month, from Jan 2016 to Dec 2018. Joins dim_date on year_month.
    CREATE TABLE gold.monthly_indicators (
        year_month              CHAR(7)       NOT NULL CONSTRAINT PK_gold_monthly_indicators PRIMARY KEY,  -- YYYY-MM
        date_key                INT           NOT NULL,   -- first day of the month
        ipca_monthly_pct        DECIMAL(9,4)  NULL,       -- IPCA inflation in the month, in %
        ipca_index              DECIMAL(12,6) NULL,       -- accumulated index, base 100 = Dec 2015
        usd_avg                 DECIMAL(9,4)  NULL,       -- average USD selling rate on business days (BRL)
        usd_month_end           DECIMAL(9,4)  NULL        -- last USD selling rate of the month (BRL)
    );
END
GO
