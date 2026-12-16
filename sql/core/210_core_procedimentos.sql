-- 210_core_procedimentos.sql
-- Procedimentos que carregam o schema core a partir da stg (história T-01).
-- Reexecutável (CREATE OR ALTER). Cada procedimento apaga e recarrega a sua
-- tabela dentro de uma transação: se algo falhar, a tabela fica como estava.
--
-- Regras comuns a todas as tabelas:
--   1. Texto: TRIM, e texto vazio vira NULL.
--   2. Conversão com TRY_CONVERT: valor inválido vira NULL. Se for coluna
--      obrigatória, a carga falha em vez de gravar dado errado.
--   3. Linha sem chave é descartada.
--   4. Chave repetida: fica uma linha só, a de _load_date mais recente.
--   5. Uso de DELETE em vez de TRUNCATE para o Data Factory conseguir executar
--      só com permissão de EXECUTE (história T-06).
--
-- Para rodar tudo: EXEC core.usp_carrega_tudo;

CREATE OR ALTER PROCEDURE core.usp_registra_carga
    @tabela VARCHAR(60), @linhas_stg INT, @linhas_core INT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO core.carga_log (tabela, linhas_stg, linhas_core)
    VALUES (@tabela, @linhas_stg, @linhas_core);
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_customers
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
                NULLIF(TRIM(customer_state), '')      AS uf,
                _load_date
            FROM stg.olist_customers
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE customer_id IS NOT NULL
        )
        INSERT INTO core.customers (customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state)
        SELECT customer_id, customer_unique_id,
               RIGHT('00000' + zip, 5),           -- prefixo de CEP sempre com 5 dígitos
               LOWER(city), UPPER(LEFT(uf, 2))
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'customers', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_sellers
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
                NULLIF(TRIM(seller_state), '')            AS uf,
                _load_date
            FROM stg.olist_sellers
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY seller_id ORDER BY _load_date DESC) AS rn
            FROM base WHERE seller_id IS NOT NULL
        )
        INSERT INTO core.sellers (seller_id, seller_zip_code_prefix, seller_city, seller_state)
        SELECT seller_id, RIGHT('00000' + zip, 5), LOWER(city), UPPER(LEFT(uf, 2))
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'sellers', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_geolocation
AS
BEGIN
    -- De cerca de 1 milhão de pontos para uma linha por prefixo de CEP.
    -- Coordenada: média dos pontos dentro do retângulo do território brasileiro
    --   (latitude entre -33,75 e 5,27; longitude entre -73,99 e -34,79).
    --   Pontos fora disso são erros da fonte e não entram na média. Se o prefixo
    --   só tem pontos fora, a coordenada fica NULL.
    -- Cidade e UF: a combinação mais frequente para o prefixo.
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
                UPPER(LEFT(NULLIF(TRIM(geolocation_state), ''), 2))  AS uf
            FROM stg.olist_geolocation
        ), coord AS (
            SELECT zip,
                   COUNT(*) AS source_points,
                   AVG(CASE WHEN lat BETWEEN -33.75 AND 5.27 AND lng BETWEEN -73.99 AND -34.79 THEN lat END) AS lat,
                   AVG(CASE WHEN lat BETWEEN -33.75 AND 5.27 AND lng BETWEEN -73.99 AND -34.79 THEN lng END) AS lng
            FROM base WHERE zip IS NOT NULL
            GROUP BY zip
        ), cidade AS (
            SELECT zip, city, uf,
                   ROW_NUMBER() OVER (PARTITION BY zip ORDER BY COUNT(*) DESC, city, uf) AS rn
            FROM base WHERE zip IS NOT NULL
            GROUP BY zip, city, uf
        )
        INSERT INTO core.geolocation (zip_code_prefix, latitude, longitude, city, state, source_points)
        SELECT c.zip, CONVERT(DECIMAL(9,6), c.lat), CONVERT(DECIMAL(9,6), c.lng), ci.city, ci.uf, c.source_points
        FROM coord AS c
        JOIN cidade AS ci ON ci.zip = c.zip AND ci.rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'geolocation', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_category_translation
AS
BEGIN
    -- A fonte traz 71 categorias traduzidas, mas os produtos usam 73.
    -- As duas que faltam entram aqui com is_manual = 1.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_category_translation), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.category_translation;
        WITH base AS (
            SELECT
                LOWER(NULLIF(TRIM(product_category_name), ''))          AS nome,
                LOWER(NULLIF(TRIM(product_category_name_english), ''))  AS nome_en,
                _load_date
            FROM stg.olist_category_translation
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY nome ORDER BY _load_date DESC) AS rn
            FROM base WHERE nome IS NOT NULL
        )
        INSERT INTO core.category_translation (product_category_name, product_category_name_english, is_manual)
        SELECT nome, nome_en, 0 FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;

        INSERT INTO core.category_translation (product_category_name, product_category_name_english, is_manual)
        SELECT m.nome, m.nome_en, 1
        FROM (VALUES
            ('pc_gamer', 'pc_gamer'),
            ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers')
        ) AS m (nome, nome_en)
        WHERE NOT EXISTS (SELECT 1 FROM core.category_translation AS t WHERE t.product_category_name = m.nome);
        SET @core = @core + @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'category_translation', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_products
AS
BEGIN
    -- Corrige a grafia da fonte: lenght -> length.
    -- Produto sem categoria (610 na fonte) fica com categoria NULL. O rótulo
    -- "sem categoria" é decisão da camada gold.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_products), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.products;
        WITH base AS (
            SELECT
                NULLIF(TRIM(product_id), '') AS product_id,
                LOWER(NULLIF(TRIM(product_category_name), '')) AS categoria,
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
        SELECT product_id, categoria, name_length, description_length, photos_qty, weight_g, length_cm, height_cm, width_cm
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'products', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_orders
AS
BEGIN
    -- Datas no formato AAAA-MM-DD HH:MM:SS (estilo 120). As colunas de data e
    -- hora passam a terminar em _at. A previsão de entrega é só data.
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
    EXEC core.usp_registra_carga 'orders', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_order_items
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
    EXEC core.usp_registra_carga 'order_items', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_order_payments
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
    EXEC core.usp_registra_carga 'order_payments', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_order_reviews
AS
BEGIN
    -- Chave: (review_id, order_id). Na fonte há 98.410 review_id distintos em
    -- 99.224 linhas, porque uma mesma avaliação pode cobrir mais de um pedido.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.olist_order_reviews), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.order_reviews;
        WITH base AS (
            SELECT
                NULLIF(TRIM(review_id), '') AS review_id,
                NULLIF(TRIM(order_id), '')  AS order_id,
                TRY_CONVERT(TINYINT, review_score) AS review_score,
                NULLIF(TRIM(review_comment_title), '')    AS titulo,
                NULLIF(TRIM(review_comment_message), '')  AS mensagem,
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
        SELECT review_id, order_id, review_score, LEFT(titulo, 100), mensagem, created_date, answered_at
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'order_reviews', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_bcb_sgs
AS
BEGIN
    -- A API do Banco Central devolve data como DD/MM/AAAA (estilo 103) e valor
    -- com ponto decimal.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @stg INT = (SELECT COUNT(*) FROM stg.bcb_sgs), @core INT;
    BEGIN TRANSACTION;
        DELETE FROM core.bcb_sgs;
        WITH base AS (
            SELECT
                TRY_CONVERT(INT, serie_codigo)                          AS serie_codigo,
                TRY_CONVERT(DATE, NULLIF(TRIM([data]), ''), 103)        AS data_referencia,
                TRY_CONVERT(DECIMAL(18,6), NULLIF(TRIM([valor]), ''))   AS valor,
                _load_date
            FROM stg.bcb_sgs
        ), dedup AS (
            SELECT *, ROW_NUMBER() OVER (PARTITION BY serie_codigo, data_referencia ORDER BY _load_date DESC) AS rn
            FROM base WHERE serie_codigo IS NOT NULL AND data_referencia IS NOT NULL
        )
        INSERT INTO core.bcb_sgs (serie_codigo, data_referencia, valor)
        SELECT serie_codigo, data_referencia, valor
        FROM dedup WHERE rn = 1;
        SET @core = @@ROWCOUNT;
    COMMIT;
    EXEC core.usp_registra_carga 'bcb_sgs', @stg, @core;
END
GO

CREATE OR ALTER PROCEDURE core.usp_carrega_tudo
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @inicio DATETIME2(0) = SYSUTCDATETIME();

    EXEC core.usp_carrega_customers;
    EXEC core.usp_carrega_sellers;
    EXEC core.usp_carrega_geolocation;
    EXEC core.usp_carrega_category_translation;
    EXEC core.usp_carrega_products;
    EXEC core.usp_carrega_orders;
    EXEC core.usp_carrega_order_items;
    EXEC core.usp_carrega_order_payments;
    EXEC core.usp_carrega_order_reviews;
    EXEC core.usp_carrega_bcb_sgs;

    -- Resumo desta execução.
    SELECT tabela, linhas_stg, linhas_core, linhas_stg - linhas_core AS diferenca, executado_em
    FROM core.carga_log
    WHERE executado_em >= @inicio
    ORDER BY carga_log_id;
END
GO
