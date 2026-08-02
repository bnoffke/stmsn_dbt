{#
  Escape hatch for catalog maintenance — run one arbitrary statement against the
  prod ducklake using dbt's own connection, so profiles.yml stays the single
  source of truth for extensions, the gcs secret and the ducklake attach.

  Intended for things dbt can't express: dropping relations left behind by models
  that were renamed or removed. Modelling logic belongs in models/, not here.

  Driven by scripts/run_sql.py (`just sql "..."`), which brackets it in the
  catalog pull/push window.
#}

{% macro run_sql(sql) %}
  {%- if execute -%}
    {%- do log("running: " ~ sql, info=true) -%}
    {%- set results = run_query(sql) -%}
    {%- if results is not none -%}
      {%- do results.print_table(max_rows=50) -%}
    {%- endif -%}
  {%- endif -%}
{% endmacro %}
