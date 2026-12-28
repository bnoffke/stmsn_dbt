{{ config(
    tags=['census', 'monthly']
)}}

{#- The block groups that hold Madison sites. Some reach past the city line, where
    there are no sites: pct_population_in_city says how much. -#}

with city as (
    select ST_MakeValid(geometry) as geom
    from {{ source('census', 'dane_places') }}
    where geoid = '5548000'
        and year = {{ var('acs5_vintage') }}
),

in_city as (
    select
        blocks.block_group_geoid,
        coalesce(
            sum(blocks.population) filter (ST_Intersects(st_pointonsurface(blocks.geom), city.geom)), 0
        ) / nullif(sum(blocks.population), 0) as pct_population_in_city
    from {{ ref('stg_census_blocks') }} blocks
    cross join city
    group by blocks.block_group_geoid
)

select
    areas.block_group_geoid,
    areas.block_group_name,
    in_city.pct_population_in_city,
    areas.geom
from {{ ref('stg_census_block_groups') }} areas
left join in_city
    on areas.block_group_geoid = in_city.block_group_geoid
where areas.block_group_geoid in (select block_group_geoid from {{ ref('fact_sites') }})
