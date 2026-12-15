{#
  Post-hook: write the latest year of this model, minus its geometry columns,
  to <tiles_export_dir>/<model name>.parquet, so scripts/tiles.py publishes it
  with the tiles as a "web asset". Browser maps read the columns they need
  from it with range requests, without attaching the catalog or touching
  geometry (DuckDB-WASM read-ahead makes geometry tables expensive to scan).

  No column lists: every non-GEOMETRY column is exported, so the file follows
  the model as it changes. geom_4326_geojson (text) is kept; readers that don't
  need it never download it. Everything here is already public in stmsn-lake.

  Like export_tile_source, this does nothing unless var('tiles_export_dir') is
  set (scripts/entrypoint.py sets it on runner builds). The year column is
  recorded in the file's key/value metadata (year_column) for tiles.py.

  Overlay models get this automatically through generate_fact_overlay; other
  models add `post_hook="{{ export_web_asset('<year column>') }}"`.
#}

{% macro export_web_asset(year_col, relation=none) %}
  {%- set export_dir = var('tiles_export_dir', none) -%}
  {%- if export_dir and execute -%}
    {%- set rel = relation if relation is not none else this -%}
    {%- set keep = [] -%}
    {%- for col in adapter.get_columns_in_relation(rel) -%}
      {%- if not col.dtype.upper().startswith('GEOMETRY') -%}
        {%- do keep.append(adapter.quote(col.name)) -%}
      {%- endif -%}
    {%- endfor -%}
    copy (
        select {{ keep | join(', ') }}
        from {{ rel }}
        where {{ year_col }} = (select max({{ year_col }}) from {{ rel }})
    ) to '{{ export_dir }}/{{ rel.identifier }}.parquet'
    (format parquet, compression zstd, row_group_size 1000000,
     kv_metadata {year_column: '{{ year_col }}'})
  {%- endif -%}
{% endmacro %}
