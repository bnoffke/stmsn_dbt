{{ config(
    tags=['parcels', 'monthly'],
    unique_key='parcel_year',
    partition_by='parcel_year'
) }}

{#-
  One row per parcel per year, next to the same parcel's prior-year row.
  Geometry-free and money as DOUBLE, so it is cheap to read remotely
  (DuckDB-WASM turns DECIMAL into unscaled integers).
-#}

{%- set money_cols = [
    'current_land_value',
    'current_improvement_value',
    'current_total_value',
    'net_taxes',
    'total_taxes',
] %}

with parcels as (
    select
        parcel_id,
        parcel_year,
        site_parcel_id,
        full_address,
        alder_district_name,
        area_plan_name,
        property_class,
        property_use,
        zoning_codes,
        base_zoning,
        lot_size,
        {%- for col in money_cols %}
        {{ col }}::double as {{ col }},
        {%- endfor %}
        is_buildable_vacant,
        vacant_context
    from {{ ref('fact_parcels') }}
)

select
    curr.parcel_id,
    curr.parcel_year,
    prev.parcel_year is not null as has_prev_year,
    curr.site_parcel_id,
    curr.full_address,
    curr.alder_district_name,
    curr.area_plan_name,
    curr.lot_size,

    prev.property_class as prev_property_class,
    curr.property_class,
    prev.property_use as prev_property_use,
    curr.property_use,
    prev.property_use is distinct from curr.property_use and prev.parcel_year is not null
        as use_changed,

    prev.zoning_codes as prev_zoning_codes,
    curr.zoning_codes,
    prev.base_zoning as prev_base_zoning,
    curr.base_zoning,
    prev.zoning_codes is distinct from curr.zoning_codes and prev.parcel_year is not null
        as zoning_changed,
    prev.base_zoning is distinct from curr.base_zoning and prev.parcel_year is not null
        as base_zoning_changed,
    case when prev.parcel_year is not null then
        list_filter(curr.zoning_codes, lambda s: not list_contains(prev.zoning_codes, s))
    end as zoning_codes_added,
    case when prev.parcel_year is not null then
        list_filter(prev.zoning_codes, lambda s: not list_contains(curr.zoning_codes, s))
    end as zoning_codes_removed,

    {%- for col in money_cols %}
    prev.{{ col }} as prev_{{ col }},
    curr.{{ col }},
    curr.{{ col }} - prev.{{ col }} as {{ col }}_change,
    (curr.{{ col }} - prev.{{ col }}) / nullif(prev.{{ col }}, 0) as {{ col }}_pct_change,
    {%- endfor %}

    -- Raw acreage (~$100 of land) platted into finished lots: a platting
    -- event, not a revaluation. Its percentage change swamps any aggregate.
    coalesce(
        prev.current_land_value <= {{ var('platted_max_prev_land_value') }}
        and curr.current_land_value >= {{ var('buildable_min_land_value') }},
        false
    ) as is_newly_platted,

    prev.is_buildable_vacant as prev_is_buildable_vacant,
    curr.is_buildable_vacant,
    curr.vacant_context

from parcels curr
left join parcels prev
    on curr.parcel_id = prev.parcel_id
    and prev.parcel_year = curr.parcel_year - 1
{% if is_incremental() %}
where curr.parcel_year >= (select max(parcel_year) from {{ this }})
{% endif %}
-- Site order within each year: apps look up one site's parcels
-- (site_parcel_id = ?), and min/max statistics then skip all but one row group.
order by curr.parcel_year, curr.site_parcel_id, curr.parcel_id
