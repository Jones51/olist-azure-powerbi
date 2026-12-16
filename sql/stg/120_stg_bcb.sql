-- 120_stg_bcb.sql
-- Tabela de staging das séries do Banco Central (história A-05). Reexecutável.
-- Uma tabela para todas as séries; a coluna serie_codigo diz qual é (433 = IPCA, 1 = dólar).
-- [data] e [valor] ficam como texto, iguais ao JSON da API (DD/MM/AAAA e ponto decimal).

IF OBJECT_ID('stg.bcb_sgs', 'U') IS NULL
BEGIN
    CREATE TABLE stg.bcb_sgs (
        [data]          NVARCHAR(20)   NULL,
        [valor]         NVARCHAR(50)   NULL,
        serie_codigo    NVARCHAR(20)   NULL,
        _source_file    NVARCHAR(400)  NULL,
        _load_date      DATETIME2(0)   NOT NULL CONSTRAINT DF_bcb_sgs_load DEFAULT (SYSUTCDATETIME())
    );
END
GO
