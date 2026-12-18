-- 300_gold_tabelas.sql
-- Tabelas do schema gold (histórias T-03, T-04 e T-05). Reexecutável.
-- O schema gold é o modelo estrela que o Power BI importa. Nomes em português,
-- porque são os que aparecem para quem monta e lê o relatório.
-- Desenho e regras em docs/setup-transformacao-gold.md.
-- As tabelas são preenchidas pelos procedimentos de 310_gold_procedimentos.sql.

------------------------------------------------------------ DIMENSÕES

IF OBJECT_ID('gold.dim_data', 'U') IS NULL
BEGIN
    -- Uma linha por dia, de 01/01/2016 a 31/12/2018.
    CREATE TABLE gold.dim_data (
        data_key            INT           NOT NULL CONSTRAINT PK_gold_dim_data PRIMARY KEY,  -- AAAAMMDD
        data                DATE          NOT NULL,
        ano                 SMALLINT      NOT NULL,
        trimestre           TINYINT       NOT NULL,
        mes                 TINYINT       NOT NULL,
        nome_mes            VARCHAR(10)   NOT NULL,
        ano_mes             CHAR(7)       NOT NULL,   -- AAAA-MM
        dia                 TINYINT       NOT NULL,
        dia_semana          TINYINT       NOT NULL,   -- 1 = segunda ... 7 = domingo
        nome_dia_semana     VARCHAR(15)   NOT NULL,
        fim_de_semana       BIT           NOT NULL
    );
END
GO

IF OBJECT_ID('gold.dim_geografia', 'U') IS NULL
BEGIN
    -- Uma linha por prefixo de CEP (5 dígitos).
    CREATE TABLE gold.dim_geografia (
        geografia_key       INT           NOT NULL CONSTRAINT PK_gold_dim_geografia PRIMARY KEY,
        cep_prefixo         CHAR(5)       NOT NULL CONSTRAINT UQ_gold_dim_geografia_cep UNIQUE,
        cidade              NVARCHAR(100) NULL,
        uf                  CHAR(2)       NULL,
        regiao              VARCHAR(15)   NULL,
        latitude            DECIMAL(9,6)  NULL,
        longitude           DECIMAL(9,6)  NULL
    );
END
GO

IF OBJECT_ID('gold.dim_cliente', 'U') IS NULL
BEGIN
    -- Uma linha por cliente único (customer_unique_id), não por pedido.
    CREATE TABLE gold.dim_cliente (
        cliente_key         INT           NOT NULL CONSTRAINT PK_gold_dim_cliente PRIMARY KEY,
        cliente_id          CHAR(32)      NOT NULL CONSTRAINT UQ_gold_dim_cliente_id UNIQUE,  -- customer_unique_id
        cep_prefixo         CHAR(5)       NULL,
        cidade              NVARCHAR(100) NULL,
        uf                  CHAR(2)       NULL,
        regiao              VARCHAR(15)   NULL,
        primeira_compra     DATE          NULL,
        qtd_pedidos         INT           NOT NULL
    );
END
GO

IF OBJECT_ID('gold.dim_produto', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_produto (
        produto_key         INT           NOT NULL CONSTRAINT PK_gold_dim_produto PRIMARY KEY,
        produto_id          CHAR(32)      NOT NULL CONSTRAINT UQ_gold_dim_produto_id UNIQUE,
        categoria           VARCHAR(100)  NOT NULL,   -- 'sem categoria' quando a fonte não informa
        categoria_ingles    VARCHAR(100)  NOT NULL,
        peso_g              INT           NULL,
        comprimento_cm      INT           NULL,
        altura_cm           INT           NULL,
        largura_cm          INT           NULL,
        volume_cm3          INT           NULL,
        qtd_fotos           INT           NULL
    );
END
GO

IF OBJECT_ID('gold.dim_vendedor', 'U') IS NULL
BEGIN
    CREATE TABLE gold.dim_vendedor (
        vendedor_key        INT           NOT NULL CONSTRAINT PK_gold_dim_vendedor PRIMARY KEY,
        vendedor_id         CHAR(32)      NOT NULL CONSTRAINT UQ_gold_dim_vendedor_id UNIQUE,
        cep_prefixo         CHAR(5)       NULL,
        cidade              NVARCHAR(100) NULL,
        uf                  CHAR(2)       NULL,
        regiao              VARCHAR(15)   NULL,
        latitude            DECIMAL(9,6)  NULL,
        longitude           DECIMAL(9,6)  NULL
    );
END
GO

------------------------------------------------------------ FATOS

IF OBJECT_ID('gold.fato_pedidos', 'U') IS NULL
BEGIN
    -- Granularidade: uma linha por pedido.
    CREATE TABLE gold.fato_pedidos (
        pedido_id               CHAR(32)      NOT NULL CONSTRAINT PK_gold_fato_pedidos PRIMARY KEY,
        data_compra_key         INT           NOT NULL,
        cliente_key             INT           NOT NULL,
        geografia_key           INT           NOT NULL,   -- local do cliente
        status_pedido           VARCHAR(20)   NOT NULL,
        entregue                BIT           NOT NULL,   -- tem data de entrega ao cliente
        data_entrega            DATE          NULL,
        data_entrega_prevista   DATE          NULL,
        dias_ate_entrega        INT           NULL,       -- da compra até a entrega
        dias_de_atraso          INT           NULL,       -- positivo = entregue depois do previsto
        entregue_com_atraso     BIT           NULL,
        qtd_itens               INT           NOT NULL,
        valor_produtos          DECIMAL(12,2) NOT NULL,
        valor_frete             DECIMAL(12,2) NOT NULL,
        valor_pago              DECIMAL(12,2) NOT NULL
    );
END
GO

IF OBJECT_ID('gold.fato_itens_pedido', 'U') IS NULL
BEGIN
    -- Granularidade: uma linha por item de pedido. É a tabela da receita.
    CREATE TABLE gold.fato_itens_pedido (
        pedido_id               CHAR(32)      NOT NULL,
        item_numero             SMALLINT      NOT NULL,
        data_compra_key         INT           NOT NULL,
        cliente_key             INT           NOT NULL,
        geografia_key           INT           NOT NULL,   -- local do cliente
        produto_key             INT           NOT NULL,
        vendedor_key            INT           NOT NULL,
        status_pedido           VARCHAR(20)   NOT NULL,
        valor_produto           DECIMAL(10,2) NOT NULL,
        valor_frete             DECIMAL(10,2) NOT NULL,
        CONSTRAINT PK_gold_fato_itens_pedido PRIMARY KEY (pedido_id, item_numero)
    );
END
GO

IF OBJECT_ID('gold.fato_pagamentos', 'U') IS NULL
BEGIN
    -- Granularidade: uma linha por pagamento de um pedido.
    CREATE TABLE gold.fato_pagamentos (
        pedido_id               CHAR(32)      NOT NULL,
        pagamento_sequencial    SMALLINT      NOT NULL,
        data_compra_key         INT           NOT NULL,
        cliente_key             INT           NOT NULL,
        geografia_key           INT           NOT NULL,
        tipo_pagamento          VARCHAR(20)   NOT NULL,
        parcelas                SMALLINT      NULL,
        valor_pagamento         DECIMAL(10,2) NOT NULL,
        CONSTRAINT PK_gold_fato_pagamentos PRIMARY KEY (pedido_id, pagamento_sequencial)
    );
END
GO

IF OBJECT_ID('gold.fato_avaliacoes', 'U') IS NULL
BEGIN
    -- Granularidade: uma linha por avaliação de um pedido.
    CREATE TABLE gold.fato_avaliacoes (
        avaliacao_id            CHAR(32)      NOT NULL,
        pedido_id               CHAR(32)      NOT NULL,
        data_avaliacao_key      INT           NULL,
        data_compra_key         INT           NOT NULL,
        cliente_key             INT           NOT NULL,
        geografia_key           INT           NOT NULL,
        nota                    TINYINT       NOT NULL,
        tem_comentario          BIT           NOT NULL,
        horas_ate_resposta      INT           NULL,
        CONSTRAINT PK_gold_fato_avaliacoes PRIMARY KEY (avaliacao_id, pedido_id)
    );
END
GO

------------------------------------------------------------ INDICADORES

IF OBJECT_ID('gold.indicadores_mensais', 'U') IS NULL
BEGIN
    -- Uma linha por mês, de jan/2016 a dez/2018. Liga na dim_data por ano_mes.
    CREATE TABLE gold.indicadores_mensais (
        ano_mes                 CHAR(7)       NOT NULL CONSTRAINT PK_gold_indicadores_mensais PRIMARY KEY,  -- AAAA-MM
        data_key                INT           NOT NULL,   -- primeiro dia do mês
        ipca_mes_pct            DECIMAL(9,4)  NULL,       -- variação do IPCA no mês, em %
        ipca_indice             DECIMAL(12,6) NULL,       -- índice acumulado, base 100 = dez/2015
        dolar_medio             DECIMAL(9,4)  NULL,       -- média do dólar de venda nos dias úteis
        dolar_fim_mes           DECIMAL(9,4)  NULL        -- último dólar de venda do mês
    );
END
GO
