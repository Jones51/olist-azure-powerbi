-- 100_stg_poc_pedidos.sql
-- Tabela de staging da prova de conceito (história F-05). Reexecutável.
-- Pode ser removida depois que a ingestão real da Olist (A-05) estiver pronta.

IF OBJECT_ID('stg.poc_pedidos', 'U') IS NULL
BEGIN
    CREATE TABLE stg.poc_pedidos (
        order_id        INT            NOT NULL,
        order_date      DATE           NOT NULL,
        customer_state  CHAR(2)        NOT NULL,
        order_value     DECIMAL(10,2)  NOT NULL,
        _load_date      DATETIME2(0)   NOT NULL CONSTRAINT DF_poc_pedidos_load DEFAULT (SYSUTCDATETIME())
    );
END
GO
