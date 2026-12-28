{#- Tracts and block groups must carry the published ACS values unchanged. -#}

with facts as (
    select 'block_group' as geography, block_group_geoid as geoid, year_number,
        acs_population, acs_population_moe, acs_renter_households, acs_renter_households_moe
    from {{ ref('fact_block_groups') }}
    union all
    select 'tract', tract_geoid, year_number,
        acs_population, acs_population_moe, acs_renter_households, acs_renter_households_moe
    from {{ ref('fact_tracts') }}
),

published as (
    select geography, geoid,
        max(estimate) filter (variable = 'B01001_001') as population,
        max(moe) filter (variable = 'B01001_001') as population_moe,
        max(estimate) filter (variable = 'B25003_003') as renters,
        max(moe) filter (variable = 'B25003_003') as renters_moe
    from {{ ref('stg_census_acs5') }}
    where acs_vintage = {{ var('acs5_vintage') }}
    group by geography, geoid
)

select facts.*
from facts
left join published using (geography, geoid)
where facts.acs_population is distinct from published.population
    or facts.acs_renter_households is distinct from published.renters
    or abs(facts.acs_population_moe - published.population_moe) > 0.001
    or abs(facts.acs_renter_households_moe - published.renters_moe) > 0.001
