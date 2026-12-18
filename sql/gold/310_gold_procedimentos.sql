-- 310_gold_procedimentos.sql
-- Procedimentos que carregam o schema gold a partir do core (T-03, T-04, T-05).
-- Reexecutável (CREATE OR ALTER). Mesmo padrão do core: cada procedimento apaga
-- e recarrega a sua tabela dentro de uma transação.
--
-- Chaves substitutas (_key): inteiros gerados com ROW_NUMBER sobre a chave da
-- fonte, em ordem. Enquanto a fonte não mudar, as chaves saem iguais a cada
-- carga. Como dimensões e fatos são sempre recarregados juntos, ficam coerentes.
--
-- Para rodar tudo: EXEC gold.usp_carrega_tudo;

CREATE OR ALTER FUNCTION gold.fn_regiao (@uf CHAR(2))
RETURNS VARCHAR(15)
AS
BEGIN
    RETURN CASE
        WHEN @uf IN ('AC','AP','AM','PA','RO','RR','TO')                THEN 'Norte'
        WHEN @uf IN ('AL','BA','CE','MA','PB','PE','PI','RN','SE')      THEN 'Nordeste'
        WHEN @uf IN ('DF','GO','MT','MS')                               THEN 'Centro-Oeste'
        WHEN @uf IN ('ES','MG','RJ','SP')                               THEN 'Sudeste'
        WHEN @uf IN ('PR','RS','SC')                                    THEN 'Sul'
    END;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_dim_data
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_data;
        WITH n AS (
            SELECT TOP (DATEDIFF(DAY, '2016-01-01', '2018-12-31') + 1)
                   ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
            FROM sys.all_objects AS a CROSS JOIN sys.all_objects AS b
        ), d AS (
            SELECT DATEADD(DAY, i, CONVERT(DATE, '2016-01-01')) AS dt FROM n
        ), s AS (
            -- 1 = segunda ... 7 = domingo, sem depender da configuração de idioma
            SELECT dt, (DATEDIFF(DAY, '1900-01-01', dt) % 7) + 1 AS dia_semana FROM d
        )
        INSERT INTO gold.dim_data (data_key, data, ano, trimestre, mes, nome_mes, ano_mes, dia, dia_semana, nome_dia_semana, fim_de_semana)
        SELECT YEAR(dt) * 10000 + MONTH(dt) * 100 + DAY(dt),
               dt, YEAR(dt), DATEPART(QUARTER, dt), MONTH(dt),
               CHOOSE(MONTH(dt), 'Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho','Agosto','Setembro','Outubro','Novembro','Dezembro'),
               CONVERT(CHAR(7), dt, 126),
               DAY(dt), dia_semana,
               CHOOSE(dia_semana, 'Segunda-feira','Terça-feira','Quarta-feira','Quinta-feira','Sexta-feira','Sábado','Domingo'),
               CASE WHEN dia_semana >= 6 THEN 1 ELSE 0 END
        FROM s;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_dim_geografia
AS
BEGIN
    -- Base: core.geolocation. Prefixos de CEP que aparecem em clientes ou
    -- vendedores e não existem na geolocalização (162 na fonte) entram com a
    -- cidade e a UF do cadastro e sem coordenada, para nenhum fato ficar sem chave.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_geografia;
        WITH cadastro AS (
            SELECT customer_zip_code_prefix AS cep, customer_city AS cidade, customer_state AS uf FROM core.customers
            UNION ALL
            SELECT seller_zip_code_prefix, seller_city, seller_state FROM core.sellers
        ), cadastro_rank AS (
            SELECT cep, cidade, uf,
                   ROW_NUMBER() OVER (PARTITION BY cep ORDER BY COUNT(*) DESC, cidade, uf) AS rn
            FROM cadastro WHERE cep IS NOT NULL
            GROUP BY cep, cidade, uf
        ), todos AS (
            SELECT zip_code_prefix AS cep, city AS cidade, state AS uf, latitude, longitude FROM core.geolocation
            UNION ALL
            SELECT c.cep, c.cidade, c.uf, NULL, NULL
            FROM cadastro_rank AS c
            WHERE c.rn = 1 AND NOT EXISTS (SELECT 1 FROM core.geolocation AS g WHERE g.zip_code_prefix = c.cep)
        )
        INSERT INTO gold.dim_geografia (geografia_key, cep_prefixo, cidade, uf, regiao, latitude, longitude)
        SELECT ROW_NUMBER() OVER (ORDER BY cep), cep, cidade, uf, gold.fn_regiao(uf), latitude, longitude
        FROM todos;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_dim_cliente
AS
BEGIN
    -- Uma linha por customer_unique_id. O endereço é o do pedido mais recente.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_cliente;
        WITH pedidos AS (
            SELECT c.customer_unique_id, c.customer_zip_code_prefix, c.customer_city, c.customer_state, o.order_purchase_at,
                   ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id ORDER BY o.order_purchase_at DESC, c.customer_id) AS rn,
                   COUNT(o.order_id) OVER (PARTITION BY c.customer_unique_id) AS qtd_pedidos,
                   MIN(o.order_purchase_at) OVER (PARTITION BY c.customer_unique_id) AS primeira_compra
            FROM core.customers AS c
            LEFT JOIN core.orders AS o ON o.customer_id = c.customer_id
        )
        INSERT INTO gold.dim_cliente (cliente_key, cliente_id, cep_prefixo, cidade, uf, regiao, primeira_compra, qtd_pedidos)
        SELECT ROW_NUMBER() OVER (ORDER BY customer_unique_id), customer_unique_id,
               customer_zip_code_prefix, customer_city, customer_state, gold.fn_regiao(customer_state),
               CONVERT(DATE, primeira_compra), qtd_pedidos
        FROM pedidos WHERE rn = 1;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_dim_produto
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_produto;
        INSERT INTO gold.dim_produto (produto_key, produto_id, categoria, categoria_ingles, peso_g,
                                      comprimento_cm, altura_cm, largura_cm, volume_cm3, qtd_fotos)
        SELECT ROW_NUMBER() OVER (ORDER BY p.product_id), p.product_id,
               COALESCE(REPLACE(p.product_category_name, '_', ' '), 'sem categoria'),
               COALESCE(REPLACE(t.product_category_name_english, '_', ' '), 'no category'),
               p.product_weight_g, p.product_length_cm, p.product_height_cm, p.product_width_cm,
               p.product_length_cm * p.product_height_cm * p.product_width_cm,
               p.product_photos_qty
        FROM core.products AS p
        LEFT JOIN core.category_translation AS t ON t.product_category_name = p.product_category_name;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_dim_vendedor
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.dim_vendedor;
        INSERT INTO gold.dim_vendedor (vendedor_key, vendedor_id, cep_prefixo, cidade, uf, regiao, latitude, longitude)
        SELECT ROW_NUMBER() OVER (ORDER BY s.seller_id), s.seller_id,
               s.seller_zip_code_prefix, s.seller_city, s.seller_state, gold.fn_regiao(s.seller_state),
               g.latitude, g.longitude
        FROM core.sellers AS s
        LEFT JOIN core.geolocation AS g ON g.zip_code_prefix = s.seller_zip_code_prefix;
    COMMIT;
END
GO

CREATE OR ALTER VIEW gold.vw_pedido_chaves
AS
    -- Apoio às cargas dos fatos: as chaves de data, cliente e geografia de cada pedido.
    SELECT o.order_id, o.order_status,
           YEAR(o.order_purchase_at) * 10000 + MONTH(o.order_purchase_at) * 100 + DAY(o.order_purchase_at) AS data_compra_key,
           dc.cliente_key, dg.geografia_key
    FROM core.orders AS o
    JOIN core.customers     AS c  ON c.customer_id = o.customer_id
    JOIN gold.dim_cliente   AS dc ON dc.cliente_id = c.customer_unique_id
    JOIN gold.dim_geografia AS dg ON dg.cep_prefixo = c.customer_zip_code_prefix;
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_fato_pedidos
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fato_pedidos;
        WITH itens AS (
            SELECT order_id, COUNT(*) AS qtd, SUM(price) AS produtos, SUM(freight_value) AS frete
            FROM core.order_items GROUP BY order_id
        ), pagos AS (
            SELECT order_id, SUM(payment_value) AS pago FROM core.order_payments GROUP BY order_id
        )
        INSERT INTO gold.fato_pedidos (pedido_id, data_compra_key, cliente_key, geografia_key, status_pedido, entregue,
                                       data_entrega, data_entrega_prevista, dias_ate_entrega, dias_de_atraso, entregue_com_atraso,
                                       qtd_itens, valor_produtos, valor_frete, valor_pago)
        SELECT o.order_id, k.data_compra_key, k.cliente_key, k.geografia_key, o.order_status,
               CASE WHEN o.order_delivered_customer_at IS NOT NULL THEN 1 ELSE 0 END,
               CONVERT(DATE, o.order_delivered_customer_at),
               o.order_estimated_delivery_date,
               DATEDIFF(DAY, o.order_purchase_at, o.order_delivered_customer_at),
               DATEDIFF(DAY, o.order_estimated_delivery_date, CONVERT(DATE, o.order_delivered_customer_at)),
               CASE WHEN o.order_delivered_customer_at IS NULL THEN NULL
                    WHEN CONVERT(DATE, o.order_delivered_customer_at) > o.order_estimated_delivery_date THEN 1 ELSE 0 END,
               COALESCE(i.qtd, 0), COALESCE(i.produtos, 0), COALESCE(i.frete, 0), COALESCE(p.pago, 0)
        FROM core.orders AS o
        JOIN gold.vw_pedido_chaves AS k ON k.order_id = o.order_id
        LEFT JOIN itens AS i ON i.order_id = o.order_id
        LEFT JOIN pagos AS p ON p.order_id = o.order_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_fato_itens_pedido
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fato_itens_pedido;
        INSERT INTO gold.fato_itens_pedido (pedido_id, item_numero, data_compra_key, cliente_key, geografia_key,
                                            produto_key, vendedor_key, status_pedido, valor_produto, valor_frete)
        SELECT i.order_id, i.order_item_id, k.data_compra_key, k.cliente_key, k.geografia_key,
               dp.produto_key, dv.vendedor_key, k.order_status, i.price, i.freight_value
        FROM core.order_items AS i
        JOIN gold.vw_pedido_chaves AS k  ON k.order_id = i.order_id
        JOIN gold.dim_produto      AS dp ON dp.produto_id = i.product_id
        JOIN gold.dim_vendedor     AS dv ON dv.vendedor_id = i.seller_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_fato_pagamentos
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fato_pagamentos;
        INSERT INTO gold.fato_pagamentos (pedido_id, pagamento_sequencial, data_compra_key, cliente_key, geografia_key,
                                          tipo_pagamento, parcelas, valor_pagamento)
        SELECT p.order_id, p.payment_sequential, k.data_compra_key, k.cliente_key, k.geografia_key,
               CASE p.payment_type
                    WHEN 'credit_card' THEN 'cartão de crédito'
                    WHEN 'debit_card'  THEN 'cartão de débito'
                    WHEN 'boleto'      THEN 'boleto'
                    WHEN 'voucher'     THEN 'voucher'
                    ELSE 'não definido' END,
               p.payment_installments, p.payment_value
        FROM core.order_payments AS p
        JOIN gold.vw_pedido_chaves AS k ON k.order_id = p.order_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_fato_avaliacoes
AS
BEGIN
    -- O texto do comentário não vem para o gold: o modelo fica leve e o
    -- relatório usa só a nota e o indicador de que houve comentário.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.fato_avaliacoes;
        INSERT INTO gold.fato_avaliacoes (avaliacao_id, pedido_id, data_avaliacao_key, data_compra_key, cliente_key, geografia_key,
                                          nota, tem_comentario, horas_ate_resposta)
        SELECT r.review_id, r.order_id,
               YEAR(r.review_created_date) * 10000 + MONTH(r.review_created_date) * 100 + DAY(r.review_created_date),
               k.data_compra_key, k.cliente_key, k.geografia_key,
               r.review_score,
               CASE WHEN r.review_comment_message IS NOT NULL THEN 1 ELSE 0 END,
               DATEDIFF(HOUR, CONVERT(DATETIME2(0), r.review_created_date), r.review_answered_at)
        FROM core.order_reviews AS r
        JOIN gold.vw_pedido_chaves AS k ON k.order_id = r.order_id;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_indicadores_mensais
AS
BEGIN
    -- IPCA (série 433): variação do mês e índice acumulado, base 100 em dez/2015.
    --   O acumulado multiplica (1 + taxa/100) mês a mês. Serve para trazer
    --   valores de meses diferentes para o mesmo poder de compra.
    -- Dólar (série 1): média dos dias úteis do mês e último valor do mês.
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM gold.indicadores_mensais;
        WITH meses AS (
            SELECT ano_mes, MIN(data_key) AS data_key FROM gold.dim_data GROUP BY ano_mes
        ), ipca AS (
            SELECT CONVERT(CHAR(7), data_referencia, 126) AS ano_mes,
                   valor AS ipca_mes_pct,
                   100 * EXP(SUM(LOG(1 + CONVERT(FLOAT, valor) / 100)) OVER (ORDER BY data_referencia)) AS ipca_indice
            FROM core.bcb_sgs WHERE serie_codigo = 433
        ), dolar AS (
            SELECT CONVERT(CHAR(7), data_referencia, 126) AS ano_mes, data_referencia, valor,
                   ROW_NUMBER() OVER (PARTITION BY CONVERT(CHAR(7), data_referencia, 126) ORDER BY data_referencia DESC) AS rn
            FROM core.bcb_sgs WHERE serie_codigo = 1
        ), dolar_mes AS (
            SELECT ano_mes, AVG(valor) AS dolar_medio, MAX(CASE WHEN rn = 1 THEN valor END) AS dolar_fim_mes
            FROM dolar GROUP BY ano_mes
        )
        INSERT INTO gold.indicadores_mensais (ano_mes, data_key, ipca_mes_pct, ipca_indice, dolar_medio, dolar_fim_mes)
        SELECT m.ano_mes, m.data_key, i.ipca_mes_pct, i.ipca_indice, d.dolar_medio, d.dolar_fim_mes
        FROM meses AS m
        LEFT JOIN ipca      AS i ON i.ano_mes = m.ano_mes
        LEFT JOIN dolar_mes AS d ON d.ano_mes = m.ano_mes;
    COMMIT;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_carrega_tudo
AS
BEGIN
    -- Ordem: dimensões, depois fatos (que dependem das chaves), depois indicadores.
    SET NOCOUNT ON; SET XACT_ABORT ON;

    -- Os fatos são esvaziados antes, para nunca apontarem para chaves antigas
    -- enquanto as dimensões são recarregadas.
    BEGIN TRANSACTION;
        DELETE FROM gold.fato_itens_pedido;
        DELETE FROM gold.fato_pagamentos;
        DELETE FROM gold.fato_avaliacoes;
        DELETE FROM gold.fato_pedidos;
    COMMIT;

    EXEC gold.usp_carrega_dim_data;
    EXEC gold.usp_carrega_dim_geografia;
    EXEC gold.usp_carrega_dim_cliente;
    EXEC gold.usp_carrega_dim_produto;
    EXEC gold.usp_carrega_dim_vendedor;
    EXEC gold.usp_carrega_fato_pedidos;
    EXEC gold.usp_carrega_fato_itens_pedido;
    EXEC gold.usp_carrega_fato_pagamentos;
    EXEC gold.usp_carrega_fato_avaliacoes;
    EXEC gold.usp_carrega_indicadores_mensais;

    SELECT t.name AS tabela, SUM(p.rows) AS linhas
    FROM sys.tables AS t
    JOIN sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
    WHERE t.schema_id = SCHEMA_ID('gold')
    GROUP BY t.name
    ORDER BY t.name;
END
GO
