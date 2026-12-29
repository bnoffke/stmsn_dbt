{#- Claims should be most, but not all, of the city's owner households: some owners
    never claim the credit. -#}

with claims as (
    select tax_year, count(*) filter (has_lottery_credit) as claims
    from {{ ref('int_tax_roll_lottery_credit') }}
    group by tax_year
),

owners as (
    select max(estimate) as owner_households
    from {{ ref('stg_census_acs5') }}
    where acs_vintage = {{ var('acs5_vintage') }}
        and geography = 'area'
        and geoid = '5548000'
        and variable = 'B25003_002'
)

select *
from claims
cross join owners
where owner_households is null
    or claims / owner_households not between 0.7 and 1
