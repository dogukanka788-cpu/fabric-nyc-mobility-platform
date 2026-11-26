-- 03_fact_taxi.sql
-- FactTaxiDaily: grain = pickup date x pickup zone
-- USD amounts are also converted to EUR with the ECB rate of the same day (economic impact page).
DROP TABLE IF EXISTS dbo.FactTaxiDaily;
CREATE TABLE dbo.FactTaxiDaily AS
SELECT CONVERT(int, CONVERT(char(8), t.pickup_date, 112)) AS date_key,
       t.pu_location_id AS zone_key,
       COUNT_BIG(*) AS trips,
       SUM(CAST(t.passenger_count AS bigint)) AS passengers,
       SUM(t.trip_distance_mi) AS distance_mi,
       SUM(t.trip_duration_min) AS duration_min,
       SUM(t.fare_amount) AS fare_usd,
       SUM(t.tip_amount) AS tip_usd,
       SUM(t.tolls_amount) AS tolls_usd,
       SUM(t.total_amount) AS total_usd,
       SUM(t.total_amount) * MAX(f.eur_per_usd) AS total_eur
FROM Silver.dbo.silver_taxi_trips t
JOIN Silver.dbo.silver_fx f ON f.fx_date = t.pickup_date
GROUP BY t.pickup_date, t.pu_location_id;

-- Check (expected: 43230 rows, 21944658 trips = row count of silver_taxi_trips, 20250101-20250630)
SELECT COUNT(*) AS row_count,
       SUM(trips) AS total_trips,
       MIN(date_key) AS first_date,
       MAX(date_key) AS last_date
FROM dbo.FactTaxiDaily;
