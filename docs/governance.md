# Data Governance Policies

## 1. Ownership and roles
- Workspace `fabric-mobility-env` (Fabric Trial capacity). Owner and sole contributor: project author.
- Intended role split for a production setup: data engineer (Bronze/Silver notebooks, pipelines), analytics engineer (Gold warehouse, semantic model), report consumers (Viewer role on the report only, no access to Bronze).

## 2. Layering and access rules
| Layer | Content | Rule |
|---|---|---|
| Bronze | Raw, immutable copies of source data | Append/replace only by ingestion jobs; never edited by hand; no reports read from Bronze |
| Silver | Cleaned and typed data | Written only by `nb_silver_*` notebooks; every rejection reason is counted (`silver_taxi_cleaning_log`) |
| Gold | Star schema for analytics | Written only by the versioned SQL scripts in `sql/gold`; reports read only from Gold |

## 3. Naming conventions
- Lakehouses and warehouse: `Bronze`, `Silver`, `wh_Gold`. Notebooks `nb_<layer>_<source>`, pipelines `pl_<source>_<layer>`, dataflows `df_<source>_<layer>`, semantic model `sm_<topic>`, report `rpt_<topic>`.
- Silver tables `silver_<entity>`; Gold dimensions `Dim<Name>`, facts `Fact<Name><Grain>`, views `vw_<Name>`.
- Columns in `snake_case`, English only. Units are part of the column name where relevant (`trip_distance_mi`, `fare_usd`, `total_eur`).

## 4. Data quality
- Rule-based cleaning in Silver (see `data_dictionary.md`), with the rule name stored for each rejected row count.
- Reconciliation checks after every layer: taxi trips in Gold (21,944,658) equal the Silver row count; dimension row counts (265 / 181 / 181 / 66).
- Unit checks: PM2.5 in µg/m³; NO2 delivered in ppm and converted to ppb in Gold.
- Time zones: OpenAQ UTC converted to America/New_York before taking the date so it matches taxi local time.
- Exchange rates: ECB publishes no rate on weekends/holidays; missing days are forward filled and flagged (`is_filled`).
- All transformations are idempotent (`overwrite` / `DROP TABLE IF EXISTS`), so a re-run gives the same result.

## 5. Privacy and security
- No personal data: the NYC taxi extract contains no driver or passenger identifiers; OpenAQ, World Bank and ECB data are public and aggregated.
- Secrets: the OpenAQ API key is not stored in the repository. It is only used at ingestion time inside the notebook and must be loaded from a secret store or a variable, never committed.
- The report is private to the workspace owner; sharing requires an explicit action.

## 6. Retention and lineage
- Bronze keeps the raw files for reprocessing. Delta tables keep history (`_delta_log`) for time travel.
- Lineage documented in `lineage.md`; each Gold table is created by exactly one SQL script.

## 7. Known limitations
- NO2 exists only for New Jersey stations near NYC; air quality is therefore compared per borough for PM2.5, and NO2 is shown at metro level only.
- Air quality is available at borough level (12 stations); Staten Island, EWR, Unknown and N/A zones have no PM2.5.
- Analysis window is 6 months (2025 H1); no seasonal conclusion about a full year.
- GDP is annual and for one country (USA); `DimGDP` has no relationship to the daily facts (many-to-many ambiguity on `year`), so it is used as a context table.
- OpenAQ was ingested with a notebook instead of Dataflow Gen2, because the API needs paging, rate-limit handling (HTTP 429 retries) and its date filter was ignored by the server.
