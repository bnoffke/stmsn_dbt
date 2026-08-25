{{
    config(
        tags=['impervious_surfaces', 'monthly']
    )
}}

select objectid as impervious_surface_id,
    "year" as impervious_surface_year,
    ST_MakeValid(geometry) as geom,
    source_area_desc as surface_type,
    shape_st_areax as impervious_surface_area,
    case when surface_type in ('Streets','Alleys','Driveways','Parking','Unpaved Parking') then 'vehicle'
         when surface_type in ('Sidewalks','Playground') then 'pedestrian'
         when surface_type in ('Sloped Roof','Flat Roof') then 'building'
         when surface_type in ('Water Body Areas','Undeveloped Areas','Other Pervious Areas','Landscaped Areas','Isolated Areas') then 'pervious'
         else 'other' end as surface_category,
    case when surface_category = 'pedestrian' then 1 else 0 end as is_people_surface,
    case when surface_category = 'vehicle' then 1 else 0 end as is_vehicle_surface,
    case when surface_category = 'pervious' then 1 else 0 end as is_pervious,
from {{ source('arcgis','madison_impervious_surfaces') }}
