{{ config(
    tags=["tax_roll", "yearly"]
) }}

{#-
  fact_tax_roll laid out for "one parcel's history" lookups.

  fact_tax_roll is partitioned by tax_year, and within a year its rows are in
  no particular order, so a lookup by parcel_id reads every row group of every
  year (~29 MB from DuckDB-WASM). Here every year of a parcel sits together:
  rows are ordered by parcel_id then tax_year, so parquet min/max statistics on
  parcel_id let a reader skip all but one row group (4,096 rows, the serving
  schema's size from ducklake_options()). A condo's units have adjacent ids, so
  a whole-building lookup stays in a few row groups.

  Rebuilt whole on each yearly run (well under a million rows). Money is
  DOUBLE: DuckDB-WASM returns DECIMAL as unscaled integers.
-#}

select
    parcel_id,
    tax_year,
    assessed_value_land::double as assessed_value_land,
    assessed_value_improvement::double as assessed_value_improvement,
    total_assessed_value::double as total_assessed_value,
    net_tax::double as net_tax,
    city_tax::double as city_tax,
    county_tax::double as county_tax,
    school_tax::double as school_tax,
    matc_tax::double as matc_tax
from {{ ref('fact_tax_roll') }}
where parcel_id is not null
order by parcel_id, tax_year
