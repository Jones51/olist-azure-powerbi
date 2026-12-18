-- 003_adf_stg_permission.sql
-- Lets Data Factory empty the staging tables before each load (story A-05). Re-runnable.
-- TRUNCATE requires ALTER on the table; db_datawriter is not enough (error found in F-05).
-- The permission covers the stg schema only. Can be run with the SQL admin login.

GRANT ALTER ON SCHEMA::stg TO [adf-olist-dev-01];
GO
