{{ config(
    tags=['census', 'monthly']
)}}

select
    geoid as tract_geoid,
    'Tract ' || name as tract_name,
    land_sqm,
    water_sqm,
    ST_MakeValid(geometry) as geom
from {{ source('census', 'dane_tracts') }}
where year = {{ var('acs5_vintage') }}
