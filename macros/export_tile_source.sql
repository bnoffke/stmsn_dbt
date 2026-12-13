{#
  Post-hook: write the latest year of a geometry model to FlatGeobuf so
  scripts/tiles.py can turn it into PMTiles with tippecanoe after the build.

  Does nothing unless var('tiles_export_dir') is set (scripts/entrypoint.py
  sets it on runner builds), so dev and ad hoc builds don't export. dbt skips
  hooks that render to an empty string.

  Keep `columns` minimal: feature IDs plus what the map needs at first paint.
  Metrics come from DuckDB and are joined onto features by ID in the browser.
#}

{% macro export_tile_source(layer, columns, year_col, geom_col='geom_4326') %}
  {%- set export_dir = var('tiles_export_dir', none) -%}
  {%- if export_dir and execute -%}
    copy (
        select
            {{ columns | join(', ') }},
            {{ geom_col }} as geom
        from {{ this }}
        where {{ year_col }} = (select max({{ year_col }}) from {{ this }})
          and {{ geom_col }} is not null
          and not st_isempty({{ geom_col }})
    ) to '{{ export_dir }}/{{ layer }}.fgb'
    (format gdal, driver 'FlatGeobuf', srs 'EPSG:4326')
  {%- endif -%}
{% endmacro %}
