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
  Files with many deleted rows are rewritten first. A delete+insert
  incremental run only marks the replaced rows deleted, so a file a table
  build or full refresh wrote with several years in it keeps serving the
  replaced year: every reader of that year still opens it and filters the
  deletes out (DuckDB-WASM pays for both the file and its delete file).
  Rewriting drops the deleted rows, keeps row order (the Hilbert and
  serving sort orders survive) and splits by the table's partitioning.
  delete_threshold is the deleted share that triggers it: 0.1 catches a
  replaced year in a two-to-ten-year file and skips a few stray deletes.

  Rewriting and merging run before the expiry so the replaced files are
  deleted in the same run.
#}

{#-
  Only commands that write data clean up. dbt also runs on-run-end hooks for
  docs generate, compile, test, etc.; the docs workflow runs `docs generate`
  against a copy of the prod catalog that it never pushes back, with
  credentials that can't touch stmsn-lake. Compaction there would fail or,
  worse, write files the real catalog never references. `run-operation`
  covers `just sql ... --cleanup`.
-#}

{% macro ducklake_cleanup(retention=none, delete_threshold=0.1) %}
  {%- if execute and flags.WHICH in ['build', 'run', 'seed', 'snapshot', 'run-operation'] -%}
    {%- set cutoff = "now() - interval '" ~ retention ~ "'" if retention else "now()" -%}
    {#- 'stmsn' is the ducklake attach alias, not target.database (the in-memory default db) -#}
    {%- do run_query("call ducklake_rewrite_data_files('stmsn', delete_threshold => " ~ delete_threshold ~ ")") -%}
    {%- do run_query("call ducklake_merge_adjacent_files('stmsn')") -%}
    {%- do run_query("call ducklake_expire_snapshots('stmsn', older_than => " ~ cutoff ~ ")") -%}
    {%- do run_query("call ducklake_cleanup_old_files('stmsn', cleanup_all => true)") -%}
  {%- endif -%}
{% endmacro %}
