-- 002_adf_user.sql
-- Grants database access to the Data Factory managed identity (story F-05). Re-runnable.
-- IMPORTANT: run it connected with a Microsoft Entra account (not the SQL login),
-- on the sqldb-olist database. The name in brackets is the Data Factory name.

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'adf-olist-dev-01')
    CREATE USER [adf-olist-dev-01] FROM EXTERNAL PROVIDER;
GO

ALTER ROLE db_datareader ADD MEMBER [adf-olist-dev-01];
ALTER ROLE db_datawriter ADD MEMBER [adf-olist-dev-01];
GRANT EXECUTE TO [adf-olist-dev-01];
GO
