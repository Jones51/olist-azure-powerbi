-- 004_adf_procedure_permission.sql
-- Lets the Data Factory managed identity run the core and gold load procedures
-- (story T-06). Re-runnable.
-- The user already had EXECUTE on the database since F-05. This script makes the
-- permission explicit per schema, which is what the orchestration actually uses.

GRANT EXECUTE ON SCHEMA::core TO [adf-olist-dev-01];
GRANT EXECUTE ON SCHEMA::gold TO [adf-olist-dev-01];
GO

-- Check: two rows are expected, core and gold, with EXECUTE and GRANT.
SELECT s.name AS schema_name, p.permission_name, p.state_desc
FROM sys.database_permissions AS p
JOIN sys.schemas AS s ON s.schema_id = p.major_id AND p.class = 3
JOIN sys.database_principals AS u ON u.principal_id = p.grantee_principal_id
WHERE u.name = 'adf-olist-dev-01' AND p.permission_name = 'EXECUTE';
