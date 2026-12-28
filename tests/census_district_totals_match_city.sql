{#-
  Districts tile the city, so block groups split across them should add back up
  to the published city figures. A gap over 2% means the split is wrong, for
  example because the 2020 block counts are missing and land area is used.
-#}

with districts as (
    select
        sum(acs_population) as population,
        sum(acs_households) as households,
        sum(acs_renter_households) as renter_households
    from {{ ref('int_census_overlay_metrics') }}
    where overlay_type = 'alder_districts'
),

city as (
    select
        max(estimate) filter (variable = 'B01001_001') as population,
        max(estimate) filter (variable = 'B25003_001') as households,
        max(estimate) filter (variable = 'B25003_003') as renter_households
    from {{ ref('stg_census_acs5') }}
    where geography = 'area'
        and geoid = '5548000'
        and acs_vintage = {{ var('acs5_vintage') }}
)

select districts.*, city.*
from districts
cross join city
where coalesce(abs(districts.population / city.population - 1), 1) > 0.02
    or coalesce(abs(districts.households / city.households - 1), 1) > 0.02
    or coalesce(abs(districts.renter_households / city.renter_households - 1), 1) > 0.02
