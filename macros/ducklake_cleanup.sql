{#
  DuckLake never deletes data files on drop/delete/replace — old snapshots
  keep them alive for time travel. Without periodic expiry, every dbt run
  (especially --full-refresh) permanently grows the data path.

  Time travel isn't valuable here (bronze is immutable, the lake is fully
  rebuildable), so expire everything but the current snapshot and delete
  files no snapshot references. Pass a retention interval (e.g. '7 days')
  to keep recent snapshots queryable instead.

  Small files are merged first: incremental models that append a day at a
  time (route traffic) otherwise accumulate dozens of tiny parquet files,
  and remote readers (DuckDB-WASM in particular) pay a round trip per file.
  Merging runs before the expiry so the replaced files are deleted in the
  same run.
#}

{% macro ducklake_cleanup(retention=none) %}
  {%- if execute -%}
    {%- set cutoff = "now() - interval '" ~ retention ~ "'" if retention else "now()" -%}
    {#- 'stmsn' is the ducklake attach alias, not target.database (the in-memory default db) -#}
    {%- do run_query("call ducklake_merge_adjacent_files('stmsn')") -%}
    {%- do run_query("call ducklake_expire_snapshots('stmsn', older_than => " ~ cutoff ~ ")") -%}
    {%- do run_query("call ducklake_cleanup_old_files('stmsn', cleanup_all => true)") -%}
  {%- endif -%}
{% endmacro %}
