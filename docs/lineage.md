# Data Lineage

```mermaid
flowchart LR
    subgraph Sources
        S1[NYC TLC<br/>Yellow taxi Parquet + zone CSV]
        S2[OpenAQ v3 API<br/>PM2.5, NO2 daily]
        S3[World Bank<br/>GDP]
        S4[ECB<br/>USD per EUR]
    end
    subgraph Bronze[Bronze lakehouse]
        B1[Files/taxi/raw + ref]
        B2[openaq_days_raw]
        B3[worldbank_gdp_raw]
        B4[ecb_fx_raw]
    end
    subgraph Silver[Silver lakehouse]
        V1[silver_taxi_trips<br/>silver_taxi_cleaning_log<br/>silver_taxi_zones]
        V2[silver_openaq_daily<br/>silver_station_borough]
        V3[silver_gdp]
        V4[silver_fx]
    end
    subgraph Gold[wh_Gold warehouse]
        G1[FactTaxiDaily]
        G2[FactAirQualityDaily]
        G3[DimZone]
        G4[DimDate]
        G5[DimGDP]
        G6[DimFX]
        G7[vw_BoroughDaily]
    end
    PBI[Semantic model sm_mobility_gold<br/>Power BI report rpt_mobility_dashboard]

    S1 -->|pipeline pl_taxi_bronze| B1
    S2 -->|Notebook_1| B2
    S3 -->|Dataflow Gen2 df_econ_bronze| B3
    S4 -->|Dataflow Gen2 df_econ_bronze| B4
    B1 -->|nb_silver_taxi| V1
    B2 -->|nb_silver_openaq| V2
    B3 -->|nb_silver_econ| V3
    B4 -->|nb_silver_econ| V4
    V1 -->|03_fact_taxi.sql| G1
    V1 -->|01_dimensions.sql| G3
    V2 -->|02_fact_air_quality.sql| G2
    V3 -->|01_dimensions.sql| G5
    V4 -->|01_dimensions.sql| G4
    V4 -->|01_dimensions.sql| G6
    V4 -->|03_fact_taxi.sql FX join| G1
    G1 --> G7
    G2 --> G7
    G1 --> PBI
    G2 --> PBI
    G3 --> PBI
    G4 --> PBI
    G5 --> PBI
    G6 --> PBI
    G7 --> PBI
```

## Step table

| Step | Tool | Input | Output |
|---|---|---|---|
| Ingest taxi | Data Pipeline `pl_taxi_bronze` (ForEach + Copy data, HTTP connector) | NYC TLC URLs (6 months + zone lookup) | Bronze `Files/taxi/...` |
| Ingest OpenAQ | Notebook `Notebook_1` (API key header, 1.1 s sleep, 429 retry) | OpenAQ `/locations`, `/sensors/{id}/days` | Bronze `openaq_days_raw` |
| Ingest GDP/FX | Dataflow Gen2 `df_econ_bronze` (Power Query M, `en-US` culture for numbers) | World Bank, ECB | Bronze `worldbank_gdp_raw`, `ecb_fx_raw` |
| Clean taxi | Notebook `nb_silver_taxi` | Bronze parquet + zone CSV | `silver_taxi_trips`, `silver_taxi_cleaning_log`, `silver_taxi_zones` |
| Clean OpenAQ | Notebook `nb_silver_openaq` | `openaq_days_raw` | `silver_openaq_daily`, `silver_station_borough` |
| Clean GDP/FX | Notebook `nb_silver_econ` | `worldbank_gdp_raw`, `ecb_fx_raw` | `silver_gdp`, `silver_fx` |
| Model Gold | T-SQL CTAS in `wh_Gold` (reads Silver SQL endpoint) | Silver tables | Dim/Fact tables, `vw_BoroughDaily` |
| Report | Semantic model + Power BI | Gold tables | 4 dashboard pages |
