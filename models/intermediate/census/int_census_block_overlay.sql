{{ config(
    tags=['census', 'monthly']
)}}

{#- Which district and plan each block belongs to, by a point inside the block.
    About 95% of people live in blocks that sit wholly in one overlay polygon. -#}

with overlays as (
    select 'alder_districts' as overlay_type, alder_district_name as overlay_name, geom
    from {{ ref('stg_alder_districts') }}
    union all
    select 'area_plans', area_plan_name, geom
    from {{ ref('stg_area_plans') }}
),

blocks as (
    select block_geoid, st_pointonsurface(geom) as point
    from {{ ref('stg_census_blocks') }}
)

select
    blocks.block_geoid,
    overlays.overlay_type,
    overlays.overlay_name
from blocks
inner join overlays
    on ST_Intersects(blocks.point, overlays.geom)
-- a point on a shared edge must not count twice
qualify row_number() over (
    partition by blocks.block_geoid, overlays.overlay_type
    order by overlays.overlay_name
) = 1
