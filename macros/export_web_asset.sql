{#
  Post-hooks: write small, geometry-free files for browser apps next to the
  tile exports, so scripts/tiles.py can publish them with the tiles. A map
  can then paint its first view from one download instead of attaching the
  catalog and scanning geometry tables from DuckDB-WASM.

  Like export_tile_source, these do nothing unless var('tiles_export_dir') is
  set (scripts/entrypoint.py sets it on runner builds), and they export only
  the latest year. Each writes <export_dir>/<name>.parquet (ZSTD, one row
  group: apps read the whole file). Money and ratios are DOUBLE (DuckDB-WASM
  and JS readers mishandle DECIMAL), counts INTEGER (no BigInt in JS).

  Never add owner or buyer/seller fields here: these files are public.
#}

{% macro export_web_asset(name, select_sql) %}
  {%- set export_dir = var('tiles_export_dir', none) -%}
  {%- if export_dir and execute -%}
    copy (
        {{ select_sql }}
    ) to '{{ export_dir }}/{{ name }}.parquet'
    (format parquet, compression zstd, row_group_size 1000000)
  {%- endif -%}
{% endmacro %}


{# Every site of the latest year: what the map colors, filters and hovers by.
   x / y: a point inside the site in EPSG:8193 (US feet), rounded to a foot,
   so apps can locate a site (bbox queries, "nearby") without geometry. #}
{% macro web_asset_sites() %}
  {{- export_web_asset('sites', "
    select
        parcel_year::integer as year,
        site_parcel_id,
        parcel_address,
        property_class,
        property_use,
        area_plan_name,
        alder_district_name,
        coalesce(len(parcel_ids), 1)::integer as parcel_count,
        current_land_value::double as current_land_value,
        current_improvement_value::double as current_improvement_value,
        current_total_value::double as current_total_value,
        net_taxes::double as net_taxes,
        lot_size::double as lot_size,
        total_dwelling_units::double as total_dwelling_units,
        -- 4 decimals is far finer than any display or color step, and
        -- compresses to half the size of full doubles.
        round(net_taxes_per_sqft_lot::double, 4) as net_taxes_per_sqft_lot,
        round(land_value_per_sqft_lot::double, 4) as land_value_per_sqft_lot,
        round(land_value_alignment_index::double, 4) as land_value_alignment_index,
        round(st_x(st_pointonsurface(geom)))::integer as x,
        round(st_y(st_pointonsurface(geom)))::integer as y
    from " ~ this ~ "
    where parcel_year = (select max(parcel_year) from " ~ this ~ ")
    order by site_parcel_id
  ") -}}
{% endmacro %}


{# Address search index: one row per addressed parcel, with its site and a
   point (EPSG:8193 feet) to fly to. #}
{% macro web_asset_addresses() %}
  {{- export_web_asset('addresses', "
    select
        parcel_year::integer as year,
        full_address,
        parcel_id,
        site_parcel_id,
        round(x_coord)::integer as x,
        round(y_coord)::integer as y
    from " ~ this ~ "
    where parcel_year = (select max(parcel_year) from " ~ this ~ ")
      and full_address is not null
    order by full_address
  ") -}}
{% endmacro %}


{# One area overlay (area plans or alder districts) for the latest year:
   metrics plus a simplified GeoJSON geometry string per area. #}
{% macro web_asset_areas(name, name_col) %}
  {{- export_web_asset(name, "
    select
        " ~ name_col ~ " as name,
        year_number::integer as year,
        geom_4326_geojson,
        total_land_value::double as total_land_value,
        total_improvement_value::double as total_improvement_value,
        total_value::double as total_value,
        total_net_taxes::double as total_net_taxes,
        total_area::double as total_area,
        net_taxes_per_sqft_lot::double as net_taxes_per_sqft_lot,
        land_value_per_sqft_lot::double as land_value_per_sqft_lot,
        land_value_alignment_index::double as land_value_alignment_index,
        taxes_per_city_maint_street_sqft::double as taxes_per_city_maint_street_sqft,
        vehicle_surface_area_per_dwelling_unit::double as vehicle_surface_area_per_dwelling_unit,
        people_to_vehicle_surface_ratio::double as people_to_vehicle_surface_ratio,
        total_people_impervious_surface_area::double as total_people_impervious_surface_area,
        total_vehicle_impervious_surface_area::double as total_vehicle_impervious_surface_area,
        total_dwelling_units::double as total_dwelling_units
    from " ~ this ~ "
    where year_number = (select max(year_number) from " ~ this ~ ")
      and geom_4326_geojson is not null
    order by name
  ") -}}
{% endmacro %}
