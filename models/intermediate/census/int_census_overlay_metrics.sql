{{ config(
    tags=['census', 'monthly']
)}}

{#-
  ACS metrics (macros/census_metrics.sql) for every overlay, one row per
  overlay_type and overlay_name. overlay_type is the alias passed to
  generate_fact_overlay.

  Tracts and block groups use their own published values (weight 1). Districts
  and plans add up block groups by int_census_overlay_weights.
-#}

{%- set metrics = census_metrics() %}
{%- set weights = ['population', 'housing_units', 'households', 'owners', 'renters'] %}

with acs as (
    select geography, geoid, variable, estimate, moe
    from {{ ref('stg_census_acs5') }}
    where acs_vintage = {{ var('acs5_vintage') }}
        and geography in ('block_group', 'tract')
),

members as (
    select
        overlay_type, overlay_name, 'block_group' as geography, block_group_geoid as geoid,
        {% for w in weights %}weight_{{ w }}{{ ', ' if not loop.last }}{% endfor %}
    from {{ ref('int_census_overlay_weights') }}
    union all
    select 'block_groups', block_group_geoid, 'block_group', block_group_geoid,
        {% for w in weights %}1{{ ', ' if not loop.last }}{% endfor %}
    from {{ ref('stg_census_block_groups') }}
    union all
    select 'tracts', tract_geoid, 'tract', tract_geoid,
        {% for w in weights %}1{{ ', ' if not loop.last }}{% endfor %}
    from {{ ref('stg_census_tracts') }}
),

metric_variables (metric, variable, weight) as (
    values
    {%- for m in metrics %}{% set last_metric = loop.last %}
    {%- for v in m.variables %}
        ('{{ m.name }}', '{{ v }}', '{{ m.weight }}'){{ ',' if not (last_metric and loop.last) }}
    {%- endfor %}
    {%- endfor %}
),

cells as (
    select
        members.overlay_type,
        members.overlay_name,
        metric_variables.metric,
        acs.estimate,
        acs.moe,
        case metric_variables.weight
            {%- for w in weights %}
            when '{{ w }}' then members.weight_{{ w }}
            {%- endfor %}
        end as weight
    from members
    inner join acs
        on members.geography = acs.geography
        and members.geoid = acs.geoid
    inner join metric_variables
        on acs.variable = metric_variables.variable
),

-- Margins combine as the root of the sum of squares. Zero estimates all carry the
-- same nominal margin, so only the largest counts (Census Bureau guidance).
totals as (
    select
        overlay_type,
        overlay_name,
        metric,
        sum(estimate * weight) as estimate,
        sqrt(
            coalesce(sum((moe * weight) ** 2) filter (estimate <> 0), 0)
            + coalesce(max((moe * weight) ** 2) filter (estimate = 0), 0)
        ) as moe
    from cells
    group by all
),

wide as (
    select
        overlay_type,
        overlay_name,
        {%- for m in metrics %}
        max(estimate) filter (metric = '{{ m.name }}') as acs_{{ m.name }},
        max(moe) filter (metric = '{{ m.name }}') as acs_{{ m.name }}_moe,
        {%- endfor %}
        list(metric order by metric) filter (
            estimate = 0 or moe / 1.645 / estimate > 0.3
        ) as acs_unreliable_metrics
    from totals
    group by all
),

published_medians as (
    select
        geography,
        geoid,
        max(estimate) filter (variable = 'B19013_001') as household_income,
        max(moe) filter (variable = 'B19013_001') as household_income_moe,
        max(estimate) filter (variable = 'B25064_001') as gross_rent,
        max(moe) filter (variable = 'B25064_001') as gross_rent_moe,
        max(estimate) filter (variable = 'B25077_001') as home_value,
        max(moe) filter (variable = 'B25077_001') as home_value_moe,
        max(estimate) filter (variable = 'B25119_002') as owner_income,
        max(moe) filter (variable = 'B25119_002') as owner_income_moe,
        max(estimate) filter (variable = 'B25119_003') as renter_income,
        max(moe) filter (variable = 'B25119_003') as renter_income_moe
    from acs
    where variable in ('B19013_001', 'B25064_001', 'B25077_001', 'B25119_002', 'B25119_003')
    group by all
),

city_medians as (
    select
        max(estimate) filter (variable = 'B25119_002') as owner_income,
        max(estimate) filter (variable = 'B25119_003') as renter_income
    from {{ ref('stg_census_acs5') }}
    where geography = 'area'
        and geoid = '5548000'
        and acs_vintage = {{ var('acs5_vintage') }}
),

-- Medians do not add up, so districts and plans get one estimated from the
-- household counts by income bracket, assuming an even spread within a bracket.
income_brackets (variable, low, high) as (
    values
        ('B19001_002', 0, 10000), ('B19001_003', 10000, 15000),
        ('B19001_004', 15000, 20000), ('B19001_005', 20000, 25000),
        ('B19001_006', 25000, 30000), ('B19001_007', 30000, 35000),
        ('B19001_008', 35000, 40000), ('B19001_009', 40000, 45000),
        ('B19001_010', 45000, 50000), ('B19001_011', 50000, 60000),
        ('B19001_012', 60000, 75000), ('B19001_013', 75000, 100000),
        ('B19001_014', 100000, 125000), ('B19001_015', 125000, 150000),
        ('B19001_016', 150000, 200000), ('B19001_017', 200000, 200000)
),

households_by_bracket as (
    select
        members.overlay_type,
        members.overlay_name,
        income_brackets.low,
        income_brackets.high,
        sum(acs.estimate * members.weight_households) as households
    from members
    inner join acs
        on members.geography = acs.geography
        and members.geoid = acs.geoid
    inner join income_brackets
        on acs.variable = income_brackets.variable
    where members.overlay_type not in ('block_groups', 'tracts')
    group by all
),

running as (
    select
        *,
        sum(households) over (
            partition by overlay_type, overlay_name order by low
        ) as households_through,
        sum(households) over (partition by overlay_type, overlay_name) as households_total
    from households_by_bracket
),

estimated_median as (
    select
        overlay_type,
        overlay_name,
        low + (high - low)
            * (households_total / 2 - (households_through - households))
            / nullif(households, 0) as household_income
    from running
    where households_through >= households_total / 2
        and households_total > 0
    qualify row_number() over (partition by overlay_type, overlay_name order by low) = 1
)

select
    wide.overlay_type,
    wide.overlay_name,
    {{ var('acs5_vintage') }} as acs_vintage,
    {%- for m in metrics %}
    wide.acs_{{ m.name }},
    wide.acs_{{ m.name }}_moe,
    {%- if m.share_of %}
    {%- set num, den = 'wide.acs_' ~ m.name, 'wide.acs_' ~ m.share_of %}
    {{ num }} / nullif({{ den }}, 0) as acs_{{ m.name }}_share,
    {{ census_share_moe(num, num ~ '_moe', den, den ~ '_moe') }} as acs_{{ m.name }}_share_moe,
    {%- endif %}
    {%- endfor %}
    coalesce(published_medians.household_income, estimated_median.household_income)
        as acs_median_household_income,
    published_medians.household_income_moe as acs_median_household_income_moe,
    published_medians.household_income is null and estimated_median.household_income is not null
        as acs_median_household_income_is_estimated,
    published_medians.gross_rent as acs_median_gross_rent,
    published_medians.gross_rent_moe as acs_median_gross_rent_moe,
    published_medians.home_value as acs_median_home_value,
    published_medians.home_value_moe as acs_median_home_value_moe,
    published_medians.owner_income as acs_median_owner_income,
    published_medians.owner_income_moe as acs_median_owner_income_moe,
    published_medians.renter_income as acs_median_renter_income,
    published_medians.renter_income_moe as acs_median_renter_income_moe,
    city_medians.owner_income as acs_median_owner_income_city,
    city_medians.renter_income as acs_median_renter_income_city,
    coalesce(wide.acs_unreliable_metrics, []) as acs_unreliable_metrics
from wide
cross join city_medians
left join published_medians
    on wide.overlay_type = published_medians.geography || 's'
    and wide.overlay_name = published_medians.geoid
left join estimated_median
    on wide.overlay_type = estimated_median.overlay_type
    and wide.overlay_name = estimated_median.overlay_name
