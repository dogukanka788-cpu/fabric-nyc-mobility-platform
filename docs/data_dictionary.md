# Data Dictionary

Period of analysis: **2025-01-01 to 2025-06-30** (NYC Taxi months available in the project). Grain and units are listed per table.

## Bronze (lakehouse `Bronze`): raw data, no changes

| Object | Type | Source | Description |
|---|---|---|---|
| `Files/taxi/raw/yellow_tripdata_2025-01..06.parquet` | Parquet files | NYC TLC (HTTP, via pipeline `pl_taxi_bronze`) | Yellow taxi trips, one file per month |
| `Files/taxi/ref/taxi_zone_lookup.csv` | CSV | NYC TLC | Zone lookup (LocationID, Borough, Zone, service_zone) |
| `Files/openaq/raw/*.json` | JSON | OpenAQ v3 API (notebook `Notebook_1`) | Raw API responses |
| `openaq_days_raw` | Delta table | OpenAQ `/sensors/{id}/days` | Daily values per sensor: `location_id`, `location_name`, `sensor_id`, `parameter`, `unit`, `date_utc`, `value` (2,513 rows) |
| `worldbank_gdp_raw` | Delta table | World Bank (Dataflow Gen2 `df_econ_bronze`) | `country_code`, `year`, `gdp_usd` (USA, 1960-2025, 66 rows) |
| `ecb_fx_raw` | Delta table | ECB (Dataflow Gen2 `df_econ_bronze`) | `TIME_PERIOD` (date), `OBS_VALUE` (USD per 1 EUR), 7,204 rows |

## Silver (lakehouse `Silver`): cleaned, typed, standardised

### `silver_taxi_trips` (21,944,658 rows; grain = one trip)
| Column | Type | Description |
|---|---|---|
| `vendor_id` | int | Taxi technology vendor |
| `passenger_count` | int | Passengers; set to NULL when outside 1-6 |
| `trip_distance_mi` | double | Trip distance in miles |
| `pu_location_id` / `do_location_id` | int | Pickup / dropoff zone (1-265), key to `silver_taxi_zones` |
| `payment_type` | int | Payment code |
| `fare_amount`, `tip_amount`, `tolls_amount`, `total_amount` | double | Amounts in USD |
| `trip_duration_min` | double | Dropoff minus pickup, in minutes |
| `pickup_date` | date | Pickup date (New York local time) |
| `pickup_hour` | int | Pickup hour 0-23 |

Cleaning rules (first matching rule wins, counts in `silver_taxi_cleaning_log`):
`null_core_field`, `pickup_outside_period` (outside 2025-01-01..2025-06-30), `dropoff_not_after_pickup`, `duration_out_of_range` (<1 or >180 min), `distance_out_of_range` (<=0 or >100 mi), `fare_out_of_range` (<=0 or >500 USD), `invalid_location` (not 1-265). Exact duplicates are dropped. About 21.94M of 24.08M raw rows are kept.

### `silver_taxi_cleaning_log`
`reason` (string), `rows` (bigint): number of rows per rejection reason, plus kept rows and exact duplicates.

### `silver_taxi_zones` (265 rows)
`location_id`, `borough`, `zone`, `service_zone`.

### `silver_station_borough` (12 rows)
`location_id`, `area`: OpenAQ station to borough mapping (Manhattan, Bronx, Brooklyn, Queens; four stations are in New Jersey).

### `silver_openaq_daily` (2,512 rows; grain = sensor x day)
`location_id`, `location_name`, `area`, `sensor_id`, `parameter` (`pm25`, `no2`), `unit` (`µg/m³` for pm25, `ppm` for no2), `obs_date` (date, converted UTC to America/New_York), `value`.
Rejected: NULL or negative value, station without borough (1 row). Duplicates removed on `location_id, sensor_id, parameter, obs_date`.

### `silver_gdp` (66 rows)
`country_code`, `year` (int), `gdp_usd`, `gdp_usd_billion`.

### `silver_fx` (10,186 daily rows, 1999-01-04 to latest)
`fx_date`, `usd_per_eur` (USD for 1 EUR), `is_filled` (true = weekend/holiday carried forward from the last valid rate, 3,044 days), `eur_per_usd` (= 1 / `usd_per_eur`).

## Gold (warehouse `wh_Gold`): star schema

### Dimensions
| Table | Rows | Key | Columns |
|---|---|---|---|
| `DimDate` | 181 | `date_key` (yyyymmdd int) | `full_date`, `year_num`, `quarter_num`, `month_num`, `month_name`, `day_num`, `day_name`, `is_weekend` |
| `DimZone` | 265 | `zone_key` (taxi LocationID) | `borough`, `zone`, `service_zone` |
| `DimFX` | 181 | `date_key` | `fx_date`, `usd_per_eur`, `eur_per_usd`, `is_filled` |
| `DimGDP` | 66 | (`country_code`, `year_num`) | `gdp_usd`, `gdp_usd_billion` (not related to the daily facts, see governance notes) |

### `FactTaxiDaily` (43,230 rows; grain = pickup date x pickup zone)
| Column | Description |
|---|---|
| `date_key` | FK to `DimDate` |
| `zone_key` | FK to `DimZone` (pickup zone) |
| `trips`, `passengers` | Number of trips, passengers |
| `distance_mi`, `duration_min` | Summed distance and duration |
| `fare_usd`, `tip_usd`, `tolls_usd`, `total_usd` | Summed amounts in USD |
| `total_eur` | `total_usd` converted with the ECB rate of the same day |

Control total: `SUM(trips)` = 21,944,658 = row count of `silver_taxi_trips`.

### `FactAirQualityDaily` (grain = day x area x parameter)
`date_key` (FK to `DimDate`), `area_name` (borough or New Jersey), `parameter`, `unit` (`µg/m³` for pm25, `ppb` for no2: converted from ppm x 1000), `avg_value`, `min_value`, `max_value`, `station_count`.

### View `vw_BoroughDaily` (grain = date x borough)
`full_date`, `is_weekend`, `borough`, `trips`, `total_usd`, `total_eur`, `pm25`. PM2.5 is NULL for boroughs without a station (Staten Island, EWR, Unknown, N/A).

### Semantic model `sm_mobility_gold` relationships
`FactTaxiDaily.date_key` -> `DimDate.date_key` (many-to-one), `FactTaxiDaily.zone_key` -> `DimZone.zone_key` (many-to-one), `FactAirQualityDaily.date_key` -> `DimDate.date_key` (many-to-one), `DimFX.date_key` -> `DimDate.date_key` (one-to-one).
