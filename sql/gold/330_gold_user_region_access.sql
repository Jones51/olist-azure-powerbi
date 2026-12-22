-- 330_gold_user_region_access.sql
-- Security mapping used by the dynamic row-level security role of the semantic model
-- (stories S-04 and S-05). Re-runnable.
--
-- gold.user_region_access   one row per user and customer region the user may see
--
-- The model role "Regional Manager" compares user_principal_name with USERPRINCIPALNAME().
-- A user with no row here sees no data. The table is not touched by gold.usp_load_all.
-- Guide: docs/setup-seguranca-acesso.md.

IF OBJECT_ID('gold.user_region_access', 'U') IS NULL
BEGIN
    CREATE TABLE gold.user_region_access (
        user_principal_name NVARCHAR(256) NOT NULL,   -- sign-in name (UPN) in Microsoft Entra
        region              VARCHAR(20)   NOT NULL,   -- same values as gold.dim_geography.region
        CONSTRAINT PK_gold_user_region_access PRIMARY KEY (user_principal_name, region)
    );
END
GO

-- Fictitious profiles. Replace the domain with the one of your Microsoft Entra tenant
-- before running (do not save the real domain in this file).
-- @own_upn is optional: your own sign-in name, so that "Test as role" in the Power BI
-- service, which evaluates USERPRINCIPALNAME() as you, returns one region.
DECLARE @domain  NVARCHAR(200) = N'contoso.onmicrosoft.com';
DECLARE @own_upn NVARCHAR(256) = NULL;

DELETE FROM gold.user_region_access;

INSERT INTO gold.user_region_access (user_principal_name, region)
VALUES (CONCAT(N'manager.southeast@', @domain), 'Southeast'),
       (CONCAT(N'manager.south@', @domain),     'South'),
       (CONCAT(N'manager.north@', @domain),     'North'),       -- one user, two regions
       (CONCAT(N'manager.north@', @domain),     'Northeast');

IF @own_upn IS NOT NULL
    INSERT INTO gold.user_region_access (user_principal_name, region) VALUES (@own_upn, 'South');
GO

-- Check 1: the mapping, one line per user.
SELECT user_principal_name, STRING_AGG(region, ', ') AS regions
FROM gold.user_region_access
GROUP BY user_principal_name;

-- Check 2: regions that do not exist in the geography dimension. Expected: no rows.
SELECT a.user_principal_name, a.region
FROM gold.user_region_access AS a
WHERE NOT EXISTS (SELECT 1 FROM gold.dim_geography AS g WHERE g.region = a.region);
