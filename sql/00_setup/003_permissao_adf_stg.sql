-- 003_permissao_adf_stg.sql
-- Permite que o Data Factory limpe as tabelas de staging antes de cada carga (história A-05). Reexecutável.
-- TRUNCATE exige ALTER na tabela; db_datawriter não basta (erro encontrado na F-05).
-- A permissão vale só para o schema stg. Pode ser rodado com o login SQL de administrador.

GRANT ALTER ON SCHEMA::stg TO [adf-olist-dev-01];
GO
