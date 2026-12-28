{% docs __overview__ %}

# Strong Towns Madison — Data Warehouse

This dbt project powers **[Strong Towns Madison](https://www.strongtownsmadison.org/)
advocacy with data**. Its goal is to turn the City of Madison's open geospatial
and assessment data into clear, defensible evidence for a more financially
resilient, productive, and people-oriented city — measuring how land is used,
what it's worth, what it pays in taxes, and how much of it we've paved.

Every model here is built to answer the kinds of questions Strong Towns asks:
*Which places produce the most value per acre? Who's subsidizing whom? How much
of a district is dedicated to moving and storing cars versus serving people?*

## What's inside

The project follows a **bronze → staging → silver → gold** medallion layout,
built on [DuckDB](https://duckdb.org/) with the `spatial` extension and
materialized into a [DuckLake](https://ducklake.select/) lakehouse: the catalog
lives in `gs://stmsn-meta` (synced around each build with optimistic
concurrency), and silver/gold tables land as Parquet under `gs://stmsn-lake/`.
Geometries are stored in Madison's local projection
(`EPSG:8193`) for accurate area/length math and reprojected to `EPSG:4326` for
web mapping.

- **Bronze** (`sources`) — raw City of Madison data landed as Parquet on Google
  Cloud Storage: ArcGIS parcels, streets, impervious surfaces, alder-district /
  area-plan / TOD overlays; the published tax roll; assessor MLS extracts; plus
  backfill and legacy lakes-and-rivers reference data; and census estimates,
  counts and boundaries for Dane County.
- **Staging** (`stg_*`, views) — cleans and conforms each source: renaming
  columns, fixing lot sizes, unioning historically broken lots, resolving
  changing tax-roll schemas, cleaning addresses, and spatially joining features
  to their alder district and area plan.
- **Silver** (`fact_parcels`, `fact_streets`, `fact_tax_roll`,
  `fact_route_traffic`) — conformed, parcel- and segment-grain fact tables
  combining geometry, assessment, tax, and traffic attributes, written to the
  `silver` schema in DuckLake.
- **Gold** — analysis-ready rollups with the metrics advocacy runs on:
  - `fact_sites` — parcels grouped into real-world *sites*, with value-per-acre,
    land-share, tax-rate, and land-value-alignment metrics.
  - `fact_alder_districts` — one row per Common Council district per year,
    rolling up parcels, streets, and impervious surfaces.
  - `fact_area_plans` — the same rollups by neighborhood/area plan.
  - `fact_tracts`, `fact_block_groups` — the same rollups by census area.

Every overlay also carries American Community Survey metrics (`acs_*`): people,
tenure, vehicles, commuting, poverty, education and rent burden, each with its
margin of error. Check `acs_unreliable_metrics` before comparing small areas.

## How to use this site

Use the **lineage graph** (bottom-right) to trace any metric back from gold to
its raw source, and browse a model to see its column-level descriptions. Column
definitions are shared across models via dbt `docs` blocks, so a term means the
same thing everywhere it appears.

## Using the data from a browser

The lake is publicly readable, so a static web page can query it with
[DuckDB-WASM](https://duckdb.org/docs/api/wasm/overview), with no backend or
credentials. The catalog is `gs://stmsn-meta/catalog/stmsn.ducklake` (replaced
on every build, served `no-cache`); table data is parquet under
`gs://stmsn-lake/`. Both allow cross-origin `GET`/`HEAD` with `Range`.

```js
const V = '1.33.1-dev57.0';   // DuckDB 1.5.4: must match the catalog's DuckDB version
const GCS = 'https://storage.googleapis.com';
const duckdb = await import(`https://cdn.jsdelivr.net/npm/@duckdb/duckdb-wasm@${V}/+esm`);
const bundle = await duckdb.selectBundle(duckdb.getJsDelivrBundles());
const shim = URL.createObjectURL(
  new Blob([`importScripts("${bundle.mainWorker}");`], { type: 'text/javascript' }));
const db = new duckdb.AsyncDuckDB(new duckdb.VoidLogger(), new Worker(shim));
await db.instantiate(bundle.mainModule, bundle.pthreadWorker);
// Partial reads: without this every file a query touches is downloaded whole.
await db.open({ filesystem: {
  reliableHeadRequests: true, allowFullHTTPReads: false, forceFullHTTPReads: false } });
const con = await db.connect();
await con.query('INSTALL ducklake; LOAD ducklake; INSTALL spatial; LOAD spatial;');
// DATA_PATH override: the catalog stores gs:// paths, which WASM can't resolve.
await con.query(`ATTACH 'ducklake:${GCS}/stmsn-meta/catalog/stmsn.ducklake' AS stmsn
  (READ_ONLY, DATA_PATH '${GCS}/stmsn-lake/', OVERRIDE_DATA_PATH true); USE stmsn;`);
```

Things to know:

- **Query tables, not views.** Views read bronze through `gs://` wildcards,
  which WASM can't expand. `fact_route_traffic` and `dim_route` are views; use
  `intermediate.int_route_traffic_daily` for route traffic.
- **Cast money to `DOUBLE`.** DECIMAL arrives in JS unscaled
  (52023426500.00 becomes `5202342650000`). BIGINT arrives as `BigInt`;
  convert before JSON or charting. `fact_parcels_yoy` already stores money as
  DOUBLE and has no geometry, so it is the cheapest table for parcel analysis.
- **Geometry is `[lon, lat]`.** `geom_4326` stores longitude first, and
  `geom_4326_geojson` (sites, districts, area plans) is ready for web maps.
- **Bytes are billed** to the project with no cap, roughly $0.12/GB. Select
  only the columns you need and filter on `parcel_year`. Geometry tables are in
  spatial (Hilbert) order with 8,192-row row groups, so filtering on `x_coord`
  / `y_coord` ranges skips most of a file.
- **Open tabs go stale** when a build replaces the catalog. Reconnect to pick up
  new data.
- **Don't surface `gs://stmsn-bronze/`.** It is public, but it contains owner,
  buyer and seller names and addresses.

### Map tiles

Don't draw parcels or sites by querying their geometry: the raw polygons are
hundreds of MB. Every build of `fact_sites` and `fact_streets` publishes the
latest year as [PMTiles](https://docs.protomaps.com/pmtiles/),
built with tippecanoe and read with range requests, so they need no tile server.
`https://storage.googleapis.com/stmsn-meta/tiles/manifest.json` (served
`no-cache`) points at the current file for each layer. Tile files are never
overwritten and are cached for a year; the previous version is kept, so a tab
opened before a rebuild keeps working.

| Layer | Feature attributes | Zooms |
|---|---|---|
| `sites` | `site_parcel_id`, `parcel_year`, `property_class` | 12–16 |
| `streets` | `street_id`, `street_year` | 11–16 |

Maps overzoom past 16. Below a layer's minimum zoom, draw `fact_alder_districts`
or `fact_area_plans` from their `geom_4326_geojson`. Tiles carry only IDs, so
query metrics with DuckDB (no geometry columns) and attach them to features by
ID: in MapLibre, add the source with the `pmtiles://` protocol and
`promoteId: 'site_parcel_id'`, then call `setFeatureState`.

There is no parcels layer. Every parcel has exactly its site's shape, so a
parcels layer would only stack duplicate polygons where several parcels share a
site (condo units). For parcel-level data, join through `site_parcel_id` and
aggregate or list the parcels per site.

### Web assets

For a fast first view, skip the catalog. The same builds publish the latest
year of selected models as geometry-free Parquet files (ZSTD, one row group)
next to the tiles, listed under `assets` in the manifest by model name with
their `url`, `year` and `bytes`. Every non-geometry column is included, so the
files follow the models; read only the columns you need with range requests
(DuckDB's `read_parquet`, or a JS reader such as hyparquet) and attach the
catalog only for drill-down queries. Like the tiles, they are immutable and
cached for a year.

| Asset | Size | Typical use |
|---|---|---|
| `fact_sites` | ~10 MB (a map's metrics are ~3 MB of it) | Site metrics; `x_coord`/`y_coord` locate each site |
| `fact_parcels` | ~10 MB (address search columns ~2 MB) | Address search, parcel lookups |
| `fact_area_plans`, `fact_alder_districts`, `fact_tracts`, `fact_block_groups` (every overlay) | small | Area metrics and `geom_4326_geojson` |

Overlays built with `generate_fact_overlay` are exported automatically; any
other model opts in with a post-hook calling `export_web_asset('<year column>')`.

`fact_sites.x_coord`/`y_coord` give every site a location without geometry.
For per-site and per-parcel lookups, use the `serving` schema, which holds
tables laid out for one access pattern (4,096-row groups):
`fact_parcels_by_site` (every non-geometry column of `fact_parcels`, ordered by
year, site and parcel) and `fact_tax_roll_by_parcel` (ordered by `parcel_id`,
then `tax_year`) each answer a site's or a building's lookup from one or two
row groups. `fact_parcels_yoy` is ordered by `site_parcel_id` within each year.
Filter with `site_parcel_id = ?` or `parcel_id between <min> and <max>` so the
row-group statistics can do the skipping.

---

**Project:** [github.com/bnoffke/stmsn-dbt](https://github.com/bnoffke/stmsn-dbt)
&nbsp;·&nbsp; **Maintainer:** Ben Noffke ([bnoffke3790@gmail.com](mailto:bnoffke3790@gmail.com))
&nbsp;·&nbsp; **Strong Towns Madison:** [strongtownsmadison.org](https://www.strongtownsmadison.org/)

{% enddocs %}
