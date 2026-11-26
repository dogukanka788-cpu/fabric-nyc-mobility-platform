-- 04_view_borough_daily.sql
-- Reporting view for the correlation page: taxi trips (pickup borough) joined with PM2.5 (same borough, same day).
-- Run this statement on its own (CREATE VIEW should be the only statement in the batch).
CREATE VIEW dbo.vw_BoroughDaily AS
SELECT d.full_date,
       d.is_weekend,
       z.borough,
       SUM(f.trips) AS trips,
       SUM(f.total_usd) AS total_usd,
       SUM(f.total_eur) AS total_eur,
       aq.avg_value AS pm25
FROM dbo.FactTaxiDaily f
JOIN dbo.DimDate d ON d.date_key = f.date_key
JOIN dbo.DimZone z ON z.zone_key = f.zone_key
LEFT JOIN dbo.FactAirQualityDaily aq
       ON aq.date_key = f.date_key
      AND aq.area_name = z.borough
      AND aq.parameter = 'pm25'
GROUP BY d.full_date, d.is_weekend, z.borough, aq.avg_value;

-- Check: trips per borough must sum to 21944658; pm25 is NULL for boroughs without a station
-- (Staten Island, EWR, Unknown, N/A).
-- SELECT borough, COUNT(*) AS day_count, SUM(trips) AS trips, ROUND(AVG(pm25), 2) AS avg_pm25
-- FROM dbo.vw_BoroughDaily GROUP BY borough ORDER BY borough;
