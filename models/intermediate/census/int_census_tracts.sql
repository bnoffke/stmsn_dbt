{{ config(
    tags=['census', 'monthly']
)}}

{#- The tracts that hold Madison sites. Some reach past the city line, where
    there are no sites: pct_population_in_city says how much. -#}

with city as (
    select ST_MakeValid(geometry) as geom
    from {{ source('census', 'dane_places') }}
    where geoid = '5548000'
        and year = {{ var('acs5_vintage') }}
),

in_city as (
    select
        blocks.tract_geoid,
        coalesce(
            sum(blocks.population) filter (ST_Intersects(st_pointonsurface(blocks.geom), city.geom)), 0
        ) / nullif(sum(blocks.population), 0) as pct_population_in_city
    from {{ ref('stg_census_blocks') }} blocks
    cross join city
    group by blocks.tract_geoid
)

select
    areas.tract_geoid,
    areas.tract_name,
    in_city.pct_population_in_city,
    areas.geom
from {{ ref('stg_census_tracts') }} areas
left join in_city
    on areas.tract_geoid = in_city.tract_geoid
where areas.tract_geoid in (select tract_geoid from {{ ref('fact_sites') }})
