# nb_silver_econ: Bronze -> Silver for World Bank GDP and ECB USD/EUR exchange rates
from pyspark.sql import functions as F
from pyspark.sql.window import Window

WS = "<WORKSPACE_ID>"
BRONZE_ID = "<BRONZE_LAKEHOUSE_ID>"
B = f"abfss://{WS}@onelake.dfs.fabric.microsoft.com/{BRONZE_ID}"


def bronze_table(name):
    for p in (f"{B}/Tables/{name}", f"{B}/Tables/dbo/{name}"):
        try:
            return spark.read.format("delta").load(p)
        except Exception:
            pass
    raise Exception("table not found: " + name)


# ---------- GDP ----------
gdp = (bronze_table("worldbank_gdp_raw")
       .filter(F.col("gdp_usd").isNotNull() & (F.col("gdp_usd") > 0))
       .dropDuplicates(["country_code", "year"])
       .withColumn("year", F.col("year").cast("int"))
       .withColumn("gdp_usd_billion", F.round(F.col("gdp_usd") / 1e9, 2)))
gdp.write.mode("overwrite").format("delta").saveAsTable("silver_gdp")
print("silver_gdp:", gdp.count(), "rows")

# ---------- FX (ECB rate = USD per 1 EUR; weekends/holidays forward filled) ----------
fx = (bronze_table("ecb_fx_raw")
      .select(F.col("TIME_PERIOD").alias("fx_date"), F.col("OBS_VALUE").alias("usd_per_eur"))
      .filter(F.col("usd_per_eur").isNotNull() & (F.col("usd_per_eur") > 0))
      .dropDuplicates(["fx_date"]))

b = fx.agg(F.min("fx_date").alias("s"), F.max("fx_date").alias("e")).first()
cal = (spark.createDataFrame([(b["s"], b["e"])], "s date, e date")
       .select(F.explode(F.sequence("s", "e")).alias("fx_date")))  # complete daily calendar

w = Window.orderBy("fx_date").rowsBetween(Window.unboundedPreceding, 0)
fx_full = (cal.join(fx, "fx_date", "left")
           .withColumn("is_filled", F.col("usd_per_eur").isNull())
           .withColumn("usd_per_eur", F.last("usd_per_eur", ignorenulls=True).over(w))
           .withColumn("eur_per_usd", F.round(1 / F.col("usd_per_eur"), 6)))  # USD -> EUR: divide by the rate
fx_full.write.mode("overwrite").format("delta").saveAsTable("silver_fx")

print("ECB days:", fx.count(), "| calendar days:", fx_full.count(),
      "| filled:", fx_full.filter("is_filled").count())
