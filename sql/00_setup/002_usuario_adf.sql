-- 002_usuario_adf.sql
-- Dá acesso ao banco para a identidade gerenciada do Data Factory (história F-05). Reexecutável.
-- IMPORTANTE: rode conectado com a sua conta Microsoft Entra (não com o login SQL),
-- no banco sqldb-olist. O nome entre colchetes é o nome do Data Factory.

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'adf-olist-dev-01')
    CREATE USER [adf-olist-dev-01] FROM EXTERNAL PROVIDER;
GO

ALTER ROLE db_datareader ADD MEMBER [adf-olist-dev-01];
ALTER ROLE db_datawriter ADD MEMBER [adf-olist-dev-01];
GRANT EXECUTE TO [adf-olist-dev-01];
GO
