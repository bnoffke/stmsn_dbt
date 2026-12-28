-- A block group can be split across districts (or plans), never counted twice.
select overlay_type, block_group_geoid
from {{ ref('int_census_overlay_weights') }}
group by overlay_type, block_group_geoid
having greatest(
    sum(weight_population), sum(weight_housing_units), sum(weight_households),
    sum(weight_owners), sum(weight_renters)
) > 1.000001
