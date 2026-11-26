-- 02_fact_air_quality.sql
-- FactAirQualityDaily: grain = day x area (borough / New Jersey) x parameter
DROP TABLE IF EXISTS dbo.FactAirQualityDaily;
CREATE TABLE dbo.FactAirQualityDaily AS
SELECT CONVERT(int, CONVERT(char(8), obs_date, 112)) AS date_key,
       area AS area_name,
       parameter,
       unit_std AS unit,
       AVG(value_std) AS avg_value,
       MIN(value_std) AS min_value,
       MAX(value_std) AS max_value,
       COUNT(DISTINCT location_id) AS station_count
FROM (
    SELECT location_id, area, parameter, obs_date,
           -- NO2 is delivered in ppm; convert to ppb for readability
           CASE WHEN parameter = 'no2' THEN value * 1000.0 ELSE value END AS value_std,
           CASE WHEN parameter = 'no2' THEN 'ppb' ELSE unit END AS unit_std
    FROM Silver.dbo.silver_openaq_daily
    WHERE obs_date >= '2025-01-01' AND obs_date < '2025-07-01'
) x
GROUP BY obs_date, area, parameter, unit_std;

-- Check (expected: 181 days per area for pm25, 180 for no2 in New Jersey)
SELECT area_name, parameter, unit,
       COUNT(*) AS day_count,
       ROUND(AVG(avg_value), 2) AS mean_value
FROM dbo.FactAirQualityDaily
GROUP BY area_name, parameter, unit
ORDER BY area_name, parameter;
