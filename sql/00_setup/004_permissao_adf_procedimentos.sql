-- 004_permissao_adf_procedimentos.sql
-- Permite que a identidade gerenciada do Data Factory execute os procedimentos
-- de carga do core e do gold (história T-06). Reexecutável.
-- O usuário já tinha EXECUTE no banco desde a F-05. Este script deixa a
-- permissão explícita por schema, que é o que a orquestração realmente usa.

GRANT EXECUTE ON SCHEMA::core TO [adf-olist-dev-01];
GRANT EXECUTE ON SCHEMA::gold TO [adf-olist-dev-01];
GO

-- Conferência: devem aparecer duas linhas, core e gold, com EXECUTE e GRANT.
SELECT s.name AS schema_nome, p.permission_name, p.state_desc
FROM sys.database_permissions AS p
JOIN sys.schemas AS s ON s.schema_id = p.major_id AND p.class = 3
JOIN sys.database_principals AS u ON u.principal_id = p.grantee_principal_id
WHERE u.name = 'adf-olist-dev-01' AND p.permission_name = 'EXECUTE';
