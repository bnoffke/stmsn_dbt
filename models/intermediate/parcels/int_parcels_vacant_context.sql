{{ config(
    tags=['parcels', 'monthly']
) }}

{#-
  Classifies each vacant parcel by what surrounds it: scattered infill in an
  established neighborhood, a lot at the edge of a new subdivision, or
  something in between. Thresholds are dbt vars (see dbt_project.yml); they
  were tuned by eye against the map for the 2026 roll, so spot-check the
  borderline cases before treating the labels as authoritative.

  Uses int_parcels values (not the tax-roll-adjusted values in fact_parcels)
  so fact_parcels can join this without a cycle.
-#}

{%- set radius = var('vacant_context_radius_ft') %}

with parcels as (
    select
        parcel_id,
        parcel_year,
        x_coord,
        y_coord,
        year_built,
        coalesce(current_improvement_value, 0) = 0 as is_unimproved,
        property_use
    from {{ ref('int_parcels') }}
    where x_coord is not null
      and y_coord is not null
),

vacant as (
    select *
    from parcels
    where property_use = 'Vacant'
      and is_unimproved
),

neighbors as (
    -- x/y are EPSG:8193 (US feet). The bounding box lets DuckDB use a range
    -- join; the distance check makes it a true radius.
    select
        v.parcel_id,
        v.parcel_year,
        count(*) filter (where nb.is_unimproved) as nearby_vacant_parcels,
        count(*) filter (where not nb.is_unimproved) as nearby_built_parcels,
        median(nb.year_built) filter (where not nb.is_unimproved and nb.year_built > 0)
            as nearby_built_median_year_built,
        count(*) filter (
            where not nb.is_unimproved
              and nb.year_built >= {{ var('vacant_context_new_build_since') }}
        ) as nearby_new_built_parcels
    from vacant v
    join parcels nb
        on nb.parcel_year = v.parcel_year
        and nb.x_coord between v.x_coord - {{ radius }} and v.x_coord + {{ radius }}
        and nb.y_coord between v.y_coord - {{ radius }} and v.y_coord + {{ radius }}
        and nb.parcel_id <> v.parcel_id
    where (nb.x_coord - v.x_coord) ^ 2 + (nb.y_coord - v.y_coord) ^ 2 <= {{ radius }} ^ 2
    group by v.parcel_id, v.parcel_year
)

select
    v.parcel_id,
    v.parcel_year,
    coalesce(nb.nearby_vacant_parcels, 0) as nearby_vacant_parcels,
    coalesce(nb.nearby_built_parcels, 0) as nearby_built_parcels,
    nb.nearby_built_median_year_built,
    coalesce(nb.nearby_new_built_parcels, 0) as nearby_new_built_parcels,
    case
        when coalesce(nb.nearby_built_parcels, 0) < {{ var('vacant_context_min_built') }}
            or coalesce(nb.nearby_vacant_parcels, 0) >= coalesce(nb.nearby_built_parcels, 0)
            or nb.nearby_new_built_parcels::double / nullif(nb.nearby_built_parcels, 0)
                >= {{ var('vacant_context_new_share') }}
            then 'subdivision_edge'
        when nb.nearby_built_median_year_built < {{ var('vacant_context_infill_max_median_year') }}
            and nb.nearby_vacant_parcels <= {{ var('vacant_context_infill_max_vacant') }}
            then 'infill'
        else 'transitional'
    end as vacant_context
from vacant v
left join neighbors nb
    on v.parcel_id = nb.parcel_id
    and v.parcel_year = nb.parcel_year
