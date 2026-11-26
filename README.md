# Unified Analytics Platform on Microsoft Fabric

NYC mobility, air quality and economic context in one medallion architecture (Bronze, Silver, Gold) on Microsoft Fabric.

**Sources:** NYC TLC Yellow Taxi (Parquet, Jan-Jun 2025), OpenAQ v3 API (PM2.5 and NO2), World Bank GDP, ECB USD/EUR rates.

## Architecture

| Layer | Item | What happens |
|---|---|---|
| Bronze | lakehouse `Bronze` | Raw files and Delta tables. Taxi via pipeline `pl_taxi_bronze`; OpenAQ via notebook `Notebook_1`; GDP and FX via Dataflow Gen2 `df_econ_bronze` |
| Silver | lakehouse `Silver` | Cleaning with logged rejection reasons, typing, time zone and unit handling (`nb_silver_taxi`, `nb_silver_openaq`, `nb_silver_econ`) |
| Gold | warehouse `wh_Gold` | Star schema built with T-SQL (`sql/gold`) |
| Serving | semantic model `sm_mobility_gold`, report `rpt_mobility_dashboard` | 4 dashboard pages |

Star schema: `FactTaxiDaily` (day x pickup zone), `FactAirQualityDaily` (day x area x parameter), `DimDate`, `DimZone`, `DimFX`, `DimGDP`, plus view `vw_BoroughDaily` for the correlation page.

See [docs/lineage.md](docs/lineage.md), [docs/data_dictionary.md](docs/data_dictionary.md) and [docs/governance.md](docs/governance.md).

## Results (2025-01-01 to 2025-06-30)
- 21,944,658 clean taxi trips (about 21.94M of 24.08M raw rows), total fares and charges about USD 616.5M.
- Manhattan accounts for roughly 87% of pickups.
- EUR/USD moved from about 1.03 to 1.17 over the period, so the same taxi revenue looks smaller in EUR; the gap grows month by month.
- No clear relationship between daily PM2.5 and daily trip counts at borough level (confounders: weekday/weekend, season, short period).

## Dashboards
| Page | Screenshot |
|---|---|
| Mobility | ![Mobility](docs/images/dashboard_1_mobility.png) |
| Air Quality | ![Air quality](docs/images/dashboard_2_air_quality.png) |
| Correlation | ![Correlation](docs/images/dashboard_3_correlation.png) |
| Economic Impact | ![Economic impact](docs/images/dashboard_4_economic_impact.png) |

## Repository structure
```
notebooks/   Silver notebooks (PySpark) exported from Fabric
sql/gold/    T-SQL scripts that create the Gold layer (run in order 01 to 04)
docs/        data dictionary, lineage, governance, dashboard screenshots
```

## How to reproduce
1. Create a Fabric workspace with lakehouses `Bronze`, `Silver` and a warehouse `wh_Gold`.
2. Run the ingestion items (pipeline, notebook, dataflow) to fill Bronze.
3. Run the Silver notebooks with `Silver` as the default lakehouse.
4. In `wh_Gold`, add the Silver SQL analytics endpoint and run `sql/gold/01` to `04` in order.
5. Create the semantic model on the Gold tables, add the relationships from `docs/data_dictionary.md`, and build the report.

## Notes and limitations
NO2 is available only for New Jersey stations; the analysis window is six months; GDP is annual for one country; OpenAQ was ingested through a notebook (not Dataflow Gen2) because of paging and rate limits. Details in [docs/governance.md](docs/governance.md).

**Secrets:** no API keys are stored in this repository. Provide the OpenAQ key at run time.
