-- 003_add_order_key.sql
-- Migration (2026-12-23, story P-03): adds order_key, an integer surrogate of
-- order_id, to the four gold fact tables. The semantic model loads order_key
-- instead of the 32-character order_id, which was the heaviest column in memory.
-- Re-runnable. A from-scratch rebuild does not need it: 300_gold_tables.sql
-- already creates the tables with this column.
--
-- Run in this order:
--   1. this file (adds the empty column);
--   2. sql/gold/310_gold_procedures.sql (the view and the loads now fill it);
--   3. EXEC gold.usp_load_all;
--   4. sql/quality/920_check_gold.sql (difference must be zero on every row).
--
-- The column is added as NULL because the tables already have rows. After step 3
-- every row is filled, and 920 checks it.

IF COL_LENGTH('gold.fact_orders', 'order_key') IS NULL
    ALTER TABLE gold.fact_orders ADD order_key INT NULL;

IF COL_LENGTH('gold.fact_order_items', 'order_key') IS NULL
    ALTER TABLE gold.fact_order_items ADD order_key INT NULL;

IF COL_LENGTH('gold.fact_payments', 'order_key') IS NULL
    ALTER TABLE gold.fact_payments ADD order_key INT NULL;

IF COL_LENGTH('gold.fact_reviews', 'order_key') IS NULL
    ALTER TABLE gold.fact_reviews ADD order_key INT NULL;

-- Check: the four tables must be listed.
SELECT OBJECT_SCHEMA_NAME(object_id) + '.' + OBJECT_NAME(object_id) AS table_name, name AS column_name
FROM sys.columns
WHERE name = 'order_key' AND OBJECT_SCHEMA_NAME(object_id) = 'gold'
ORDER BY table_name;
