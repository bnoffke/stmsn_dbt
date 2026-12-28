{{ config(
    tags=['census', 'monthly']
)}}

{#- Share of each block group's 2020 people, homes and households in each
    district / plan. Denominators cover the whole block group, so the part
    outside the city is left out rather than pushed onto the city side. -#}

{%- set measures = ['population', 'housing_units', 'households', 'owners', 'renters', 'land_sqm'] %}

with block_groups as (
    select
        block_group_geoid,
        {%- for m in measures %}
        sum({{ m }}) as {{ m }}{{ ',' if not loop.last }}
        {%- endfor %}
    from {{ ref('stg_census_blocks') }}
    group by block_group_geoid
),

parts as (
    select
        overlay.overlay_type,
        overlay.overlay_name,
        blocks.block_group_geoid,
        {%- for m in measures %}
        sum(blocks.{{ m }}) as {{ m }}{{ ',' if not loop.last }}
        {%- endfor %}
    from {{ ref('stg_census_blocks') }} blocks
    inner join {{ ref('int_census_block_overlay') }} overlay
        on blocks.block_geoid = overlay.block_geoid
    group by all
),

shares as (
    select
        parts.overlay_type,
        parts.overlay_name,
        parts.block_group_geoid,
        {%- for m in measures %}
        parts.{{ m }} / nullif(block_groups.{{ m }}, 0) as {{ m }}{{ ',' if not loop.last }}
        {%- endfor %}
    from parts
    inner join block_groups
        on parts.block_group_geoid = block_groups.block_group_geoid
)

-- Where a block group had none of something in 2020, borrow the next closest share.
select
    overlay_type,
    overlay_name,
    block_group_geoid,
    coalesce(population, land_sqm, 0) as weight_population,
    coalesce(housing_units, land_sqm, 0) as weight_housing_units,
    coalesce(households, housing_units, land_sqm, 0) as weight_households,
    coalesce(owners, households, housing_units, land_sqm, 0) as weight_owners,
    coalesce(renters, households, housing_units, land_sqm, 0) as weight_renters
from shares
