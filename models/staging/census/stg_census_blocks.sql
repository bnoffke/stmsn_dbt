{{ config(
    tags=['census', 'monthly']
)}}

{#- 2020 blocks nest exactly in the 2020 block groups and tracts. -#}

with counts as (
    select
        geoid,
        max(value) filter (label = 'population') as population,
        max(value) filter (label = 'housing_units') as housing_units,
        max(value) filter (label = 'households') as households,
        sum(value) filter (label in ('owned_with_mortgage', 'owned_free_and_clear')) as owners,
        max(value) filter (label = 'renters') as renters
    from {{ source('census', 'dane_decennial_blocks') }}
    where year = 2020
    group by geoid
)

select
    blocks.geoid as block_geoid,
    left(blocks.geoid, 12) as block_group_geoid,
    left(blocks.geoid, 11) as tract_geoid,
    blocks.land_sqm,
    counts.population,
    counts.housing_units,
    counts.households,
    counts.owners,
    counts.renters,
    ST_MakeValid(blocks.geometry) as geom
from {{ source('census', 'dane_blocks') }} blocks
left join counts
    on blocks.geoid = counts.geoid
where blocks.year = 2020
