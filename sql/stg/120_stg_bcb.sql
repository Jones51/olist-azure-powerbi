-- 120_stg_bcb.sql
-- Staging table for the Central Bank of Brazil (BCB) series (story A-05). Re-runnable.
-- One table for every series; series_code tells which one (433 = IPCA inflation, 1 = US dollar).
-- [data] and [valor] are the field names of the API's JSON and stay as text,
-- exactly as received (DD/MM/YYYY and decimal point), following the stg rule.

IF OBJECT_ID('stg.bcb_sgs', 'U') IS NULL
BEGIN
    CREATE TABLE stg.bcb_sgs (
        [data]          NVARCHAR(20)   NULL,
        [valor]         NVARCHAR(50)   NULL,
        series_code     NVARCHAR(20)   NULL,
        _source_file    NVARCHAR(400)  NULL,
        _load_date      DATETIME2(0)   NOT NULL CONSTRAINT DF_bcb_sgs_load DEFAULT (SYSUTCDATETIME())
    );
END
GO
