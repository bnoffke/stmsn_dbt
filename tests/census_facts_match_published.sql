{#- Tracts and block groups must carry the published ACS values unchanged, and
    the tenure breakdowns must add up to all owners and all renters. -#}

{%- set checks = {
    'acs_population': 'B01001_001',
    'acs_renter_households': 'B25003_003',
    'acs_renter_households_2_units': 'B25032_016',
    'acs_owner_households_2_units': 'B25032_005',
    'acs_renter_households_black': 'B25003B_003',
    'acs_owner_households_hispanic': 'B25003I_002',
} %}
{%- set ages = ['under_35', '35_64', '65_plus'] %}

with facts as (
    {%- for geography, geoid, model in [
        ('block_group', 'block_group_geoid', 'fact_block_groups'), ('tract', 'tract_geoid', 'fact_tracts')
    ] %}
    select
        '{{ geography }}' as geography, {{ geoid }} as geoid, year_number,
        acs_owner_households,
        {% for t in ['owner', 'renter'] -%}
        {% for a in ages %}acs_{{ t }}_households_{{ a }}{{ ' + ' if not loop.last }}{% endfor %} as {{ t }}_ages,
        {% endfor -%}
        {% for c in checks %}{{ c }}, {{ c }}_moe{{ ', ' if not loop.last }}{% endfor %}
    from {{ ref(model) }}
    {{ 'union all' if not loop.last }}
    {%- endfor %}
),

published as (
    select geography, geoid,
        {%- for c, v in checks.items() %}
        max(estimate) filter (variable = '{{ v }}') as {{ c }}_published,
        max(moe) filter (variable = '{{ v }}') as {{ c }}_moe_published{{ ',' if not loop.last }}
        {%- endfor %}
    from {{ ref('stg_census_acs5') }}
    where acs_vintage = {{ var('acs5_vintage') }}
    group by geography, geoid
)

select facts.*
from facts
left join published using (geography, geoid)
where owner_ages is distinct from acs_owner_households
    or renter_ages is distinct from acs_renter_households
    {%- for c in checks %}
    or {{ c }} is distinct from {{ c }}_published
    or abs({{ c }}_moe - {{ c }}_moe_published) > 0.001
    {%- endfor %}
