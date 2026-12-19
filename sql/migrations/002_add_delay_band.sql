-- 002_add_delay_band.sql
-- Migration (2026-12-19, story R-04): adds the delay band of each order to
-- gold.fact_orders, for the Delivery & Satisfaction report page.
-- Re-runnable. A from-scratch rebuild does not need it: 300_gold_tables.sql
-- already creates the table with these columns.
--
-- The two columns are computed from days_late and persisted, so the rule lives
-- in one place and gold.usp_load_fact_orders does not change. No reload needed.
--
--   days_late       delay_band              delay_band_order
--   NULL            Not delivered           0
--   <= 0            On time                 1
--   1 to 3          1 to 3 days late        2
--   4 to 7          4 to 7 days late        3
--   > 7             More than 7 days late   4

IF COL_LENGTH('gold.fact_orders', 'delay_band') IS NULL
    ALTER TABLE gold.fact_orders ADD
        delay_band AS CAST(CASE
                WHEN days_late IS NULL THEN 'Not delivered'
                WHEN days_late <= 0    THEN 'On time'
                WHEN days_late <= 3    THEN '1 to 3 days late'
                WHEN days_late <= 7    THEN '4 to 7 days late'
                ELSE 'More than 7 days late' END AS VARCHAR(25)) PERSISTED,
        delay_band_order AS CAST(CASE
                WHEN days_late IS NULL THEN 0
                WHEN days_late <= 0    THEN 1
                WHEN days_late <= 3    THEN 2
                WHEN days_late <= 7    THEN 3
                ELSE 4 END AS TINYINT) PERSISTED;
GO

-- Result to check: five rows; the three "late" bands add up to 6,535 orders.
SELECT delay_band_order, delay_band, COUNT(*) AS orders
FROM gold.fact_orders
GROUP BY delay_band_order, delay_band
ORDER BY delay_band_order;
