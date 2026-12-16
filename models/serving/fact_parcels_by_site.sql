{{ config(
    tags=["parcels", "monthly"]
) }}

{#-
  fact_parcels laid out for "one site's parcels" lookups.

  fact_parcels is in Hilbert (spatial) order so map reads by location skip row
  groups, but its 8,192-row groups each cover a wide area: a lookup by
  site_parcel_id, even with a bbox, reads 1-3 MB from DuckDB-WASM. Here rows are
  ordered by year, then site, then parcel, so parquet min/max statistics on
  site_parcel_id (or parcel_id, whose ids sort next to their site's) let a reader
  skip all but one row group (4,096 rows, the serving schema's size from
  ducklake_options()). A 642-unit condo building stays within one or two.

  Every column but the geometry, so it follows fact_parcels with nothing to keep
  in sync; readers pay only for the columns they select. Rebuilt whole with
  fact_parcels (monthly).
-#}

select * exclude (geom, geom_4326)
from {{ ref('fact_parcels') }}
order by parcel_year, site_parcel_id, parcel_id
