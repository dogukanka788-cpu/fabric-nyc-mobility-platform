# nb_silver_openaq: Bronze -> Silver for OpenAQ daily air quality
# Default lakehouse of the notebook = Silver (write target). Bronze is read through its OneLake abfss path.
from pyspark.sql import functions as F

WS = "<WORKSPACE_ID>"        # fabric-mobility-env workspace id
BRONZE_ID = "<BRONZE_LAKEHOUSE_ID>"
B = f"abfss://{WS}@onelake.dfs.fabric.microsoft.com/{BRONZE_ID}"


def bronze_table(name):
    for p in (f"{B}/Tables/{name}", f"{B}/Tables/dbo/{name}"):
        try:
            return spark.read.format("delta").load(p)
        except Exception:
            pass
    raise Exception("table not found: " + name)


raw = bronze_table("openaq_days_raw")
raw.groupBy("parameter", "unit").count().show()  # unit check: pm25 = ug/m3, no2 = ppm

# station -> borough mapping (12 stations near NYC; NO2 stations are all in New Jersey)
stations = [(384, "Manhattan"), (625, "Manhattan"), (626, "Bronx"), (628, "Queens"), (631, "Queens"),
            (648, "Brooklyn"), (664, "Brooklyn"), (665, "Bronx"),
            (857, "New Jersey"), (971, "New Jersey"), (1122, "New Jersey"), (1496, "New Jersey")]
sb = spark.createDataFrame(stations, "location_id int, area string")
sb.write.mode("overwrite").format("delta").saveAsTable("silver_station_borough")

# OpenAQ timestamps are UTC; taxi timestamps are New York local time -> convert before taking the date
ts = F.from_utc_timestamp(F.to_timestamp("date_utc"), "America/New_York")
df = (raw.join(sb, "location_id", "left")
         .withColumn("obs_date", F.to_date(ts))
         .select("location_id", "location_name", "area", "sensor_id", "parameter", "unit", "obs_date", "value"))

total = df.count()
bad = df.filter(F.col("value").isNull() | (F.col("value") < 0) | F.col("area").isNull()).count()
clean = (df.filter(F.col("value").isNotNull() & (F.col("value") >= 0) & F.col("area").isNotNull())
           .dropDuplicates(["location_id", "sensor_id", "parameter", "obs_date"]))
clean.write.mode("overwrite").format("delta").saveAsTable("silver_openaq_daily")
print("raw:", total, "| rejected:", bad, "| silver:", clean.count())

clean.groupBy("area", "parameter").agg(F.count("*").alias("day_count"),
                                       F.round(F.avg("value"), 2).alias("mean_value")).orderBy("area", "parameter").show()
