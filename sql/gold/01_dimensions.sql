-- 01_dimensions.sql
-- Gold layer (wh_Gold): dimension tables built from the Silver lakehouse
-- (read through the Silver SQL analytics endpoint, three-part names).
-- Note: Fabric Warehouse does not support nvarchar, so DATENAME() results are cast to varchar.

-- DimZone
DROP TABLE IF EXISTS dbo.DimZone;
CREATE TABLE dbo.DimZone AS
SELECT CAST(location_id AS int) AS zone_key, borough, zone, service_zone
FROM Silver.dbo.silver_taxi_zones;

-- DimDate (project period: 2025 H1)
DROP TABLE IF EXISTS dbo.DimDate;
CREATE TABLE dbo.DimDate AS
SELECT CONVERT(int, CONVERT(char(8), fx_date, 112)) AS date_key,
       CAST(fx_date AS date) AS full_date,
       YEAR(fx_date) AS year_num,
       DATEPART(quarter, fx_date) AS quarter_num,
       MONTH(fx_date) AS month_num,
       CAST(DATENAME(month, fx_date) AS varchar(20)) AS month_name,
       DAY(fx_date) AS day_num,
       CAST(DATENAME(weekday, fx_date) AS varchar(20)) AS day_name,
       -- 2000-01-01 was a Saturday, so remainder 0/1 = Sat/Sun (independent of DATEFIRST)
       CASE WHEN DATEDIFF(day, '2000-01-01', fx_date) % 7 IN (0, 1) THEN 1 ELSE 0 END AS is_weekend
FROM Silver.dbo.silver_fx
WHERE fx_date >= '2025-01-01' AND fx_date < '2025-07-01';

-- DimFX
DROP TABLE IF EXISTS dbo.DimFX;
CREATE TABLE dbo.DimFX AS
SELECT CONVERT(int, CONVERT(char(8), fx_date, 112)) AS date_key,
       CAST(fx_date AS date) AS fx_date,
       usd_per_eur, eur_per_usd, is_filled
FROM Silver.dbo.silver_fx
WHERE fx_date >= '2025-01-01' AND fx_date < '2025-07-01';

-- DimGDP
DROP TABLE IF EXISTS dbo.DimGDP;
CREATE TABLE dbo.DimGDP AS
SELECT country_code, [year] AS year_num, gdp_usd, gdp_usd_billion
FROM Silver.dbo.silver_gdp;

-- Row count check (expected: 265 / 181 / 181 / 66)
SELECT 'DimZone' AS table_name, COUNT(*) AS row_count FROM dbo.DimZone
UNION ALL SELECT 'DimDate', COUNT(*) FROM dbo.DimDate
UNION ALL SELECT 'DimFX', COUNT(*) FROM dbo.DimFX
UNION ALL SELECT 'DimGDP', COUNT(*) FROM dbo.DimGDP;
