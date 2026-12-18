-- 001_rename_to_english.sql
-- One-off migration (2026-12-18): removes the database objects that were created
-- with Portuguese names, so the English-named scripts can recreate them.
-- Re-runnable. It is NOT part of a from-scratch rebuild: a new database never
-- had these objects.
--
-- Nothing here is lost for good. Every dropped table is rebuilt from stg by
-- core.usp_load_all and gold.usp_load_all. The stg data is not touched, except
-- for one column rename.
--
-- Run order afterwards: 200, 210 (core), 300, 310 (gold),
-- then EXEC core.usp_load_all; EXEC gold.usp_load_all;

------------------------------------------------------------ stg

-- stg.bcb_sgs.serie_codigo -> series_code (keeps the 786 loaded rows)
IF COL_LENGTH('stg.bcb_sgs', 'serie_codigo') IS NOT NULL
    EXEC sp_rename 'stg.bcb_sgs.serie_codigo', 'series_code', 'COLUMN';
GO

------------------------------------------------------------ gold (old names)

DROP PROCEDURE IF EXISTS gold.usp_carrega_tudo;
DROP PROCEDURE IF EXISTS gold.usp_carrega_dim_data;
DROP PROCEDURE IF EXISTS gold.usp_carrega_dim_geografia;
DROP PROCEDURE IF EXISTS gold.usp_carrega_dim_cliente;
DROP PROCEDURE IF EXISTS gold.usp_carrega_dim_produto;
DROP PROCEDURE IF EXISTS gold.usp_carrega_dim_vendedor;
DROP PROCEDURE IF EXISTS gold.usp_carrega_fato_pedidos;
DROP PROCEDURE IF EXISTS gold.usp_carrega_fato_itens_pedido;
DROP PROCEDURE IF EXISTS gold.usp_carrega_fato_pagamentos;
DROP PROCEDURE IF EXISTS gold.usp_carrega_fato_avaliacoes;
DROP PROCEDURE IF EXISTS gold.usp_carrega_indicadores_mensais;
DROP VIEW IF EXISTS gold.vw_pedido_chaves;
DROP FUNCTION IF EXISTS gold.fn_regiao;
GO

DROP TABLE IF EXISTS gold.fato_itens_pedido;
DROP TABLE IF EXISTS gold.fato_pagamentos;
DROP TABLE IF EXISTS gold.fato_avaliacoes;
DROP TABLE IF EXISTS gold.fato_pedidos;
DROP TABLE IF EXISTS gold.indicadores_mensais;
DROP TABLE IF EXISTS gold.dim_data;
DROP TABLE IF EXISTS gold.dim_geografia;
DROP TABLE IF EXISTS gold.dim_cliente;
DROP TABLE IF EXISTS gold.dim_produto;
DROP TABLE IF EXISTS gold.dim_vendedor;
GO

------------------------------------------------------------ core (old names)

DROP PROCEDURE IF EXISTS core.usp_carrega_tudo;
DROP PROCEDURE IF EXISTS core.usp_carrega_customers;
DROP PROCEDURE IF EXISTS core.usp_carrega_sellers;
DROP PROCEDURE IF EXISTS core.usp_carrega_geolocation;
DROP PROCEDURE IF EXISTS core.usp_carrega_category_translation;
DROP PROCEDURE IF EXISTS core.usp_carrega_products;
DROP PROCEDURE IF EXISTS core.usp_carrega_orders;
DROP PROCEDURE IF EXISTS core.usp_carrega_order_items;
DROP PROCEDURE IF EXISTS core.usp_carrega_order_payments;
DROP PROCEDURE IF EXISTS core.usp_carrega_order_reviews;
DROP PROCEDURE IF EXISTS core.usp_carrega_bcb_sgs;
DROP PROCEDURE IF EXISTS core.usp_registra_carga;
GO

-- core.carga_log only held run history; core.load_log replaces it.
DROP TABLE IF EXISTS core.carga_log;
GO

-- core.bcb_sgs had Portuguese column names. It is dropped only while it still
-- has them, and 200_core_tables.sql recreates it with English names.
IF COL_LENGTH('core.bcb_sgs', 'serie_codigo') IS NOT NULL
    DROP TABLE core.bcb_sgs;
GO

------------------------------------------------------------ check

-- Expected: no rows. Any row is an object that still has a Portuguese name.
SELECT s.name AS schema_name, o.name AS object_name, o.type_desc
FROM sys.objects AS o
JOIN sys.schemas AS s ON s.schema_id = o.schema_id
WHERE s.name IN ('stg', 'core', 'gold')
  AND (o.name LIKE '%carrega%' OR o.name LIKE '%fato[_]%' OR o.name LIKE '%cliente%'
       OR o.name LIKE '%produto%' OR o.name LIKE '%vendedor%' OR o.name LIKE '%geografia%' OR o.name LIKE '%avaliac%'
       OR o.name LIKE '%pagamento%' OR o.name LIKE '%indicadores%' OR o.name LIKE '%carga%' OR o.name LIKE '%regiao%'
       OR o.name = 'dim_data');
