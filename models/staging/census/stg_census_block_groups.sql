{{ config(
    tags=['census', 'monthly']
)}}

select
    geoid as block_group_geoid,
    'Block Group ' || name as block_group_name,
    land_sqm,
    water_sqm,
    ST_MakeValid(geometry) as geom
from {{ source('census', 'dane_block_groups') }}
where year = {{ var('acs5_vintage') }}
