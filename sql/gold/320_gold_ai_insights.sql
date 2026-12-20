-- 320_gold_ai_insights.sql
-- Generative AI layer of the report (story R-08). Re-runnable.
--
-- gold.ai_insights           one short text per report page, written at each load
-- gold.usp_get_ai_requests   builds, per page, the request sent to the language model:
--                            only aggregated indicators, never row-level data
-- gold.usp_save_ai_insight   stores the text returned by the model
--
-- The Data Factory pipeline pl_generate_ai_insights calls the two procedures.
-- Guide: docs/setup-relatorio-r08.md.

IF OBJECT_ID('gold.ai_insights', 'U') IS NULL
BEGIN
    CREATE TABLE gold.ai_insights (
        page_name       VARCHAR(40)   NOT NULL CONSTRAINT PK_gold_ai_insights PRIMARY KEY,  -- overview, sales, delivery
        insight_text    NVARCHAR(400) NOT NULL,
        model_name      VARCHAR(80)   NOT NULL,
        period_label    VARCHAR(40)   NOT NULL,   -- period the text talks about
        generated_at    DATETIME2(0)  NOT NULL    -- UTC
    );
END
GO

CREATE OR ALTER PROCEDURE gold.usp_get_ai_requests
    @cutoff_date DATE = '2018-08-31'   -- last complete month of the dataset (same as [Data Cutoff Date] in the model)
AS
BEGIN
    SET NOCOUNT ON;

    -- Current period: January 1st of the cutoff year up to the cutoff date.
    -- Previous period: the same days one year earlier.
    DECLARE @cur_from  INT = YEAR(@cutoff_date) * 10000 + 101,
            @cur_to    INT = CONVERT(INT, CONVERT(CHAR(8), @cutoff_date, 112)),
            @prev_from INT = (YEAR(@cutoff_date) - 1) * 10000 + 101,
            @prev_to   INT = CONVERT(INT, CONVERT(CHAR(8), DATEADD(YEAR, -1, @cutoff_date), 112));
    DECLARE @period VARCHAR(40) = CONCAT('Jan-', FORMAT(@cutoff_date, 'MMM yyyy', 'en-US'));

    -- Revenue and freight (item grain).
    DECLARE @rev_cur DECIMAL(18,2), @rev_prev DECIMAL(18,2), @freight_cur DECIMAL(18,2);
    SELECT @rev_cur     = SUM(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  THEN product_amount END),
           @rev_prev    = SUM(CASE WHEN purchase_date_key BETWEEN @prev_from AND @prev_to THEN product_amount END),
           @freight_cur = SUM(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  THEN freight_amount END)
    FROM gold.fact_order_items;

    -- Orders and delivery (order grain).
    DECLARE @ord_cur INT, @ord_prev INT, @deliv_cur INT, @deliv_prev INT, @late_cur INT, @late_prev INT, @days_cur DECIMAL(10,2);
    SELECT @ord_cur    = SUM(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  THEN 1 ELSE 0 END),
           @ord_prev   = SUM(CASE WHEN purchase_date_key BETWEEN @prev_from AND @prev_to THEN 1 ELSE 0 END),
           @deliv_cur  = SUM(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  AND is_delivered = 1 THEN 1 ELSE 0 END),
           @deliv_prev = SUM(CASE WHEN purchase_date_key BETWEEN @prev_from AND @prev_to AND is_delivered = 1 THEN 1 ELSE 0 END),
           @late_cur   = SUM(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  AND is_late = 1 THEN 1 ELSE 0 END),
           @late_prev  = SUM(CASE WHEN purchase_date_key BETWEEN @prev_from AND @prev_to AND is_late = 1 THEN 1 ELSE 0 END),
           @days_cur   = AVG(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  THEN CAST(days_to_deliver AS DECIMAL(10,2)) END)
    FROM gold.fact_orders;

    -- Review scores, overall and by delivery outcome.
    DECLARE @score_cur DECIMAL(10,4), @score_prev DECIMAL(10,4), @score_late DECIMAL(10,4), @score_on_time DECIMAL(10,4);
    SELECT @score_cur  = AVG(CASE WHEN purchase_date_key BETWEEN @cur_from  AND @cur_to  THEN CAST(review_score AS DECIMAL(10,4)) END),
           @score_prev = AVG(CASE WHEN purchase_date_key BETWEEN @prev_from AND @prev_to THEN CAST(review_score AS DECIMAL(10,4)) END)
    FROM gold.fact_reviews;
    SELECT @score_late    = AVG(CASE WHEN o.is_late = 1          THEN CAST(r.review_score AS DECIMAL(10,4)) END),
           @score_on_time = AVG(CASE WHEN o.delay_band_order = 1 THEN CAST(r.review_score AS DECIMAL(10,4)) END)
    FROM gold.fact_reviews AS r
    JOIN gold.fact_orders  AS o ON o.order_id = r.order_id
    WHERE r.purchase_date_key BETWEEN @cur_from AND @cur_to;

    -- Leaders of the current period.
    DECLARE @top_category VARCHAR(100), @top_category_rev DECIMAL(18,2),
            @top_state CHAR(2), @top_state_rev DECIMAL(18,2),
            @worst_state CHAR(2), @worst_state_rate DECIMAL(10,4);
    SELECT TOP (1) @top_category = p.category, @top_category_rev = SUM(i.product_amount)
    FROM gold.fact_order_items AS i JOIN gold.dim_product AS p ON p.product_key = i.product_key
    WHERE i.purchase_date_key BETWEEN @cur_from AND @cur_to
    GROUP BY p.category ORDER BY SUM(i.product_amount) DESC;
    SELECT TOP (1) @top_state = g.state, @top_state_rev = SUM(i.product_amount)
    FROM gold.fact_order_items AS i JOIN gold.dim_geography AS g ON g.geography_key = i.geography_key
    WHERE i.purchase_date_key BETWEEN @cur_from AND @cur_to
    GROUP BY g.state ORDER BY SUM(i.product_amount) DESC;
    -- State with the highest late rate, among states with at least 100 delivered orders.
    SELECT TOP (1) @worst_state = g.state,
                   @worst_state_rate = SUM(CASE WHEN o.is_late = 1 THEN 1.0 ELSE 0 END) / COUNT(*)
    FROM gold.fact_orders AS o JOIN gold.dim_geography AS g ON g.geography_key = o.geography_key
    WHERE o.purchase_date_key BETWEEN @cur_from AND @cur_to AND o.is_delivered = 1
    GROUP BY g.state HAVING COUNT(*) >= 100
    ORDER BY SUM(CASE WHEN o.is_late = 1 THEN 1.0 ELSE 0 END) / COUNT(*) DESC;

    -- Target agreed for the case: previous year (same period) plus 10%.
    DECLARE @target DECIMAL(18,2) = @rev_prev * 1.10;

    DECLARE @system NVARCHAR(1000) =
        N'You are a senior business analyst writing the insight line of an executive dashboard for a Brazilian '
      + N'e-commerce marketplace. Write one or two plain sentences in English, at most 170 characters in total. '
      + N'Use only the numbers provided, say what matters most and why, and do not use markdown, lists or quotes. '
      + N'Amounts are in Brazilian reais (R$).';

    DECLARE @overview NVARCHAR(2000) = CONCAT(
        N'Page: Executive Overview. Main question: are we hitting the revenue target? Period: ', @period, N' against the same months of the previous year. ',
        N'Revenue: R$ ', FORMAT(@rev_cur, 'N0', 'en-US'), N' (previous year R$ ', FORMAT(@rev_prev, 'N0', 'en-US'), N'). ',
        N'Revenue target (previous year + 10%): R$ ', FORMAT(@target, 'N0', 'en-US'),
        N'; revenue reached ', FORMAT(@rev_cur / NULLIF(@target, 0), 'P0', 'en-US'), N' of the target. ',
        N'Orders: ', FORMAT(@ord_cur, 'N0', 'en-US'), N' (previous year ', FORMAT(@ord_prev, 'N0', 'en-US'), N'). ',
        N'Late delivery rate: ', FORMAT(1.0 * @late_cur / NULLIF(@deliv_cur, 0), 'P1', 'en-US'),
        N' (previous year ', FORMAT(1.0 * @late_prev / NULLIF(@deliv_prev, 0), 'P1', 'en-US'), N'). ',
        N'Average review score: ', FORMAT(@score_cur, 'N2', 'en-US'), N' (previous year ', FORMAT(@score_prev, 'N2', 'en-US'), N').');

    DECLARE @sales NVARCHAR(2000) = CONCAT(
        N'Page: Sales. Main question: where does revenue come from? Period: ', @period, N'. ',
        N'Revenue: R$ ', FORMAT(@rev_cur, 'N0', 'en-US'), N', ', FORMAT((@rev_cur - @rev_prev) / NULLIF(@rev_prev, 0), 'P0', 'en-US'),
        N' above the same months of the previous year. ',
        N'Top category: ', @top_category, N' with ', FORMAT(@top_category_rev / NULLIF(@rev_cur, 0), 'P1', 'en-US'), N' of revenue. ',
        N'Top customer state: ', @top_state, N' with ', FORMAT(@top_state_rev / NULLIF(@rev_cur, 0), 'P1', 'en-US'), N' of revenue. ',
        N'Freight equals ', FORMAT(@freight_cur / NULLIF(@rev_cur, 0), 'P1', 'en-US'), N' of product revenue. ',
        N'Average order value: R$ ', FORMAT(@rev_cur / NULLIF(@ord_cur, 0), 'N2', 'en-US'), N'.');

    DECLARE @delivery NVARCHAR(2000) = CONCAT(
        N'Page: Delivery and Satisfaction. Main question: how does delivery affect customer satisfaction? Period: ', @period, N'. ',
        N'Late delivery rate: ', FORMAT(1.0 * @late_cur / NULLIF(@deliv_cur, 0), 'P1', 'en-US'),
        N' (previous year ', FORMAT(1.0 * @late_prev / NULLIF(@deliv_prev, 0), 'P1', 'en-US'), N'). ',
        N'Average delivery time: ', FORMAT(@days_cur, 'N1', 'en-US'), N' days. ',
        N'Average review score of orders delivered on time: ', FORMAT(@score_on_time, 'N2', 'en-US'),
        N'; of orders delivered late: ', FORMAT(@score_late, 'N2', 'en-US'), N'. ',
        N'State with the highest late rate: ', @worst_state, N' with ', FORMAT(@worst_state_rate, 'P1', 'en-US'), N'.');

    -- One row per page. request_body is the JSON sent to the generateContent endpoint.
    -- maxOutputTokens also counts the tokens the model spends thinking: with 1,000 the first
    -- run returned a sentence cut in the middle, so the limit is well above the text size.
    SELECT v.page_name,
           @period AS period_label,
           v.prompt_text,
           CONCAT(N'{"system_instruction":{"parts":[{"text":"', STRING_ESCAPE(@system, 'json'),
                  N'"}]},"contents":[{"parts":[{"text":"', STRING_ESCAPE(v.prompt_text, 'json'),
                  N'"}]}],"generationConfig":{"maxOutputTokens":4000,"thinkingConfig":{"thinkingLevel":"low"}}}') AS request_body
    FROM (VALUES ('overview', @overview), ('sales', @sales), ('delivery', @delivery)) AS v (page_name, prompt_text)
    ORDER BY CASE v.page_name WHEN 'overview' THEN 1 WHEN 'sales' THEN 2 ELSE 3 END;
END
GO

CREATE OR ALTER PROCEDURE gold.usp_save_ai_insight
    @page_name    VARCHAR(40),
    @insight_text NVARCHAR(MAX),
    @model_name   VARCHAR(80),
    @period_label VARCHAR(40)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    -- One line of plain text: no line breaks, no markdown asterisks, at most 400 characters.
    DECLARE @clean NVARCHAR(400) = LEFT(LTRIM(RTRIM(
        REPLACE(REPLACE(REPLACE(@insight_text, CHAR(13), N' '), CHAR(10), N' '), N'*', N''))), 400);
    IF @clean IS NULL OR @clean = N''
        THROW 50001, 'The model returned an empty text; the previous insight was kept.', 1;
    -- A text that does not end a sentence was cut by the model's output limit.
    IF RIGHT(@clean, 1) NOT IN (N'.', N'!', N'?')
        THROW 50002, 'The model returned an incomplete sentence; the previous insight was kept.', 1;

    BEGIN TRANSACTION;
        UPDATE gold.ai_insights
        SET insight_text = @clean, model_name = @model_name, period_label = @period_label, generated_at = SYSUTCDATETIME()
        WHERE page_name = @page_name;
        IF @@ROWCOUNT = 0
            INSERT INTO gold.ai_insights (page_name, insight_text, model_name, period_label, generated_at)
            VALUES (@page_name, @clean, @model_name, @period_label, SYSUTCDATETIME());
    COMMIT;
END
GO

-- Check 1: the three requests. Read prompt_text and compare with the report (Year = 2018):
-- revenue R$ 7,385,906 against R$ 3,113,000; late rate 7.7% against 3.5%; scores 4.30 on time and 2.24 late.
EXEC gold.usp_get_ai_requests;
GO
-- Check 2: the texts stored so far (empty until the pipeline runs).
SELECT page_name, insight_text, model_name, period_label, generated_at FROM gold.ai_insights;
