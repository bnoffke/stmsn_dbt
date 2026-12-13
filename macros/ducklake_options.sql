{#
  Catalog-level DuckLake options, applied at the start of every run so prod
  and dev catalogs stay configured the same way. Options persist in the
  catalog and survive --full-refresh (they are scoped to the schema, not the
  table).

  parquet_row_group_size: silver tables are a few files of ~80k rows each,
  which the default (122,880 rows) writes as a single row group. Smaller row
  groups, combined with the Hilbert ordering in the geometry models, let
  remote readers skip most of a file when they filter on location. DuckDB
  rounds the size up to a multiple of 2,048.
#}

{% macro ducklake_options() %}
  {%- if execute -%}
    {%- do run_query("create schema if not exists stmsn.silver") -%}
    {%- do run_query(
        "call stmsn.set_option('parquet_row_group_size', " ~ var('lake_row_group_size')
        ~ ", schema => 'silver')"
    ) -%}
  {%- endif -%}
{% endmacro %}
