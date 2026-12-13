{#
  zoning_all is a comma-separated list whose order is not stable between
  years ('SR-C1, WP-12' in 2025 can be 'WP-12, SR-C1' in 2026), so comparing
  the raw strings flags parcels as rezoned when only the order changed.
  These macros parse it into a sorted, de-duplicated list that compares
  cleanly with `=` / `<>` and set functions like list_has_all.
#}

{% macro zoning_codes(column) -%}
    list_sort(list_distinct(list_filter(
        list_transform(string_split(coalesce({{ column }}, ''), ','), lambda s: upper(trim(s))),
        lambda s: s <> ''
    )))
{%- endmacro %}


{#
  Overlay districts sit on top of a base district and are mixed into
  zoning_all: WP-* (wellhead protection), HIS-* (historic districts) and
  W (wetland). Everything else is a base district (SR-C1, TR-V2, PD, CC-T, ...).
  Input must already be a list from zoning_codes().
#}
{% macro base_zoning_codes(codes) -%}
    list_filter({{ codes }}, lambda s: not (s like 'WP-%' or s like 'HIS-%' or s = 'W'))
{%- endmacro %}
