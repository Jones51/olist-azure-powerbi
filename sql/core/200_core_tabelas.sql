-- 200_core_tabelas.sql
-- Tabelas do schema core (história T-01). Reexecutável.
-- Regra do schema core: os mesmos dados da stg, com tipos corretos, textos
-- limpos, chave primária e sem duplicidade. Os nomes seguem a fonte, com as
-- correções listadas em docs/setup-transformacao-t01.md.
-- As tabelas são preenchidas pelos procedimentos de 210_core_procedimentos.sql.

IF OBJECT_ID('core.customers', 'U') IS NULL
BEGIN
    CREATE TABLE core.customers (
        customer_id                 CHAR(32)       NOT NULL CONSTRAINT PK_core_customers PRIMARY KEY,
        customer_unique_id          CHAR(32)       NOT NULL,
        customer_zip_code_prefix    CHAR(5)        NULL,
        customer_city               NVARCHAR(100)  NULL,
        customer_state              CHAR(2)        NULL
    );
END
GO

IF OBJECT_ID('core.sellers', 'U') IS NULL
BEGIN
    CREATE TABLE core.sellers (
        seller_id                   CHAR(32)       NOT NULL CONSTRAINT PK_core_sellers PRIMARY KEY,
        seller_zip_code_prefix      CHAR(5)        NULL,
        seller_city                 NVARCHAR(100)  NULL,
        seller_state                CHAR(2)        NULL
    );
END
GO

IF OBJECT_ID('core.geolocation', 'U') IS NULL
BEGIN
    -- Uma linha por prefixo de CEP (a fonte tem cerca de 1 milhão de pontos).
    CREATE TABLE core.geolocation (
        zip_code_prefix             CHAR(5)        NOT NULL CONSTRAINT PK_core_geolocation PRIMARY KEY,
        latitude                    DECIMAL(9,6)   NULL,
        longitude                   DECIMAL(9,6)   NULL,
        city                        NVARCHAR(100)  NULL,
        state                       CHAR(2)        NULL,
        source_points               INT            NOT NULL
    );
END
GO

IF OBJECT_ID('core.category_translation', 'U') IS NULL
BEGIN
    CREATE TABLE core.category_translation (
        product_category_name           VARCHAR(100) NOT NULL CONSTRAINT PK_core_category_translation PRIMARY KEY,
        product_category_name_english   VARCHAR(100) NOT NULL,
        is_manual                       BIT          NOT NULL CONSTRAINT DF_core_category_translation_manual DEFAULT (0)
    );
END
GO

IF OBJECT_ID('core.products', 'U') IS NULL
BEGIN
    CREATE TABLE core.products (
        product_id                  CHAR(32)       NOT NULL CONSTRAINT PK_core_products PRIMARY KEY,
        product_category_name       VARCHAR(100)   NULL,
        product_name_length         INT            NULL,
        product_description_length  INT            NULL,
        product_photos_qty          INT            NULL,
        product_weight_g            INT            NULL,
        product_length_cm           INT            NULL,
        product_height_cm           INT            NULL,
        product_width_cm            INT            NULL
    );
END
GO

IF OBJECT_ID('core.orders', 'U') IS NULL
BEGIN
    CREATE TABLE core.orders (
        order_id                        CHAR(32)      NOT NULL CONSTRAINT PK_core_orders PRIMARY KEY,
        customer_id                     CHAR(32)      NOT NULL,
        order_status                    VARCHAR(20)   NOT NULL,
        order_purchase_at               DATETIME2(0)  NOT NULL,
        order_approved_at               DATETIME2(0)  NULL,
        order_delivered_carrier_at      DATETIME2(0)  NULL,
        order_delivered_customer_at     DATETIME2(0)  NULL,
        order_estimated_delivery_date   DATE          NULL
    );
END
GO

IF OBJECT_ID('core.order_items', 'U') IS NULL
BEGIN
    CREATE TABLE core.order_items (
        order_id                    CHAR(32)       NOT NULL,
        order_item_id               SMALLINT       NOT NULL,
        product_id                  CHAR(32)       NOT NULL,
        seller_id                   CHAR(32)       NOT NULL,
        shipping_limit_at           DATETIME2(0)   NULL,
        price                       DECIMAL(10,2)  NOT NULL,
        freight_value               DECIMAL(10,2)  NOT NULL,
        CONSTRAINT PK_core_order_items PRIMARY KEY (order_id, order_item_id)
    );
END
GO

IF OBJECT_ID('core.order_payments', 'U') IS NULL
BEGIN
    CREATE TABLE core.order_payments (
        order_id                    CHAR(32)       NOT NULL,
        payment_sequential          SMALLINT       NOT NULL,
        payment_type                VARCHAR(20)    NULL,
        payment_installments        SMALLINT       NULL,
        payment_value               DECIMAL(10,2)  NOT NULL,
        CONSTRAINT PK_core_order_payments PRIMARY KEY (order_id, payment_sequential)
    );
END
GO

IF OBJECT_ID('core.order_reviews', 'U') IS NULL
BEGIN
    -- Na fonte, review_id se repete em pedidos diferentes. A chave é o par.
    CREATE TABLE core.order_reviews (
        review_id                   CHAR(32)        NOT NULL,
        order_id                    CHAR(32)        NOT NULL,
        review_score                TINYINT         NOT NULL,
        review_comment_title        NVARCHAR(100)   NULL,
        review_comment_message      NVARCHAR(4000)  NULL,
        review_created_date         DATE            NULL,
        review_answered_at          DATETIME2(0)    NULL,
        CONSTRAINT PK_core_order_reviews PRIMARY KEY (review_id, order_id)
    );
END
GO

IF OBJECT_ID('core.bcb_sgs', 'U') IS NULL
BEGIN
    -- Séries do Banco Central: 433 = IPCA mensal (%), 1 = dólar de venda diário (R$).
    CREATE TABLE core.bcb_sgs (
        serie_codigo                INT            NOT NULL,
        data_referencia             DATE           NOT NULL,
        valor                       DECIMAL(18,6)  NOT NULL,
        CONSTRAINT PK_core_bcb_sgs PRIMARY KEY (serie_codigo, data_referencia)
    );
END
GO

IF OBJECT_ID('core.carga_log', 'U') IS NULL
BEGIN
    -- Registro de cada carga: quantas linhas havia na stg e quantas ficaram no core.
    CREATE TABLE core.carga_log (
        carga_log_id                INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_core_carga_log PRIMARY KEY,
        tabela                      VARCHAR(60)    NOT NULL,
        linhas_stg                  INT            NOT NULL,
        linhas_core                 INT            NOT NULL,
        executado_em                DATETIME2(0)   NOT NULL CONSTRAINT DF_core_carga_log_em DEFAULT (SYSUTCDATETIME())
    );
END
GO
