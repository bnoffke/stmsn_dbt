{{ config(
    tags=['impervious_surfaces', 'monthly']
)}}

select *
from {{ ref('stg_impervious_surfaces') }}
where surface_category = 'pedestrian'
