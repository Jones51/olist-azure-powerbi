-- 005_powerbi_reader.sql
-- Read-only database user for the Power BI service (story V-02). Re-runnable.
-- Run in the sqldb-olist database (not in master), as the server administrator.
--
-- The semantic model is published in a different Microsoft Entra tenant, so the scheduled
-- refresh signs in with this contained SQL user. It can only read the gold schema.
-- Replace the password placeholder when running and keep it only in the data source
-- credentials of the Power BI service. Never save the real password in this file.

IF DATABASE_PRINCIPAL_ID('pbi_service_reader') IS NULL
    CREATE USER [pbi_service_reader] WITH PASSWORD = N'<replace-with-a-strong-password>';
GO

GRANT SELECT ON SCHEMA::gold TO [pbi_service_reader];
GO

-- Check: one row is expected, SELECT on the gold schema.
SELECT u.name AS user_name, s.name AS schema_name, p.permission_name, p.state_desc
FROM sys.database_permissions AS p
JOIN sys.schemas AS s ON s.schema_id = p.major_id AND p.class = 3
JOIN sys.database_principals AS u ON u.principal_id = p.grantee_principal_id
WHERE u.name = 'pbi_service_reader';
