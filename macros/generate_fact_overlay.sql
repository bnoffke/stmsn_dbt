{% macro generate_fact_overlay(overlay_ref,overlay_alias,overlay_name,display_geom_col=none,extra_cols=[]) %}

{#- Every overlay is published for browser maps (see export_web_asset). -#}
{{ config(post_hook="{{ export_web_asset('year_number') }}") }}

{% set ref_streets_join = "int_streets_join_" ~ overlay_alias %}

with parcel_info as (
    select 
        {{overlay_alias}}.{{overlay_name}},
        {{overlay_alias}}.geom,
        {% if display_geom_col %}{{overlay_alias}}.{{display_geom_col}},{% endif %}
        parcels.parcel_year,

        count(parcels.site_parcel_id) as total_parcels,
        sum(parcels.bedrooms) as total_bedrooms,
        sum(parcels.current_land_value) as total_land_value,
        sum(parcels.current_improvement_value) as total_improvement_value,
        sum(parcels.current_total_value) as total_value,
        sum(parcels.previous_land_value) as previous_land_value,
        sum(parcels.previous_improvement_value) as previous_improvement_value,
        sum(parcels.previous_total_value) as previous_total_value,
        
        sum(parcels.net_taxes) as total_net_taxes,
        sum(parcels.total_taxes) as total_taxes,
        sum(parcels.total_dwelling_units) as total_dwelling_units,
        sum(case when parcels.total_taxes > 0 then parcels.lot_size else 0 end) as total_area,

        max(parcels.current_total_land_value_city) as current_total_land_value_city,
        max(parcels.current_total_value_city) as current_total_value_city,
        max(parcels.total_net_taxes_city) as total_net_taxes_city,

        sum(parcels.total_taxes) / total_area as avg_taxes_per_sqft

    from {{ ref(overlay_ref) }} {{overlay_alias}}
    left outer join {{ ref('fact_sites') }} parcels
        on {{overlay_alias}}.{{overlay_name}} = parcels.{{overlay_name}}
        {% if is_incremental() %}
        and parcels.parcel_year >= (select max(year_number) from {{ this }})
        {% endif %}
    group by
        {{overlay_alias}}.{{overlay_name}},
        {{overlay_alias}}.geom,
        {% if display_geom_col %}{{overlay_alias}}.{{display_geom_col}},{% endif %}
        parcels.parcel_year
),

street_info as (
    select
        {{overlay_alias}}.{{overlay_name}},
        {{overlay_alias}}.geom,
        streets.street_year,
        
        sum(streets.street_width * streets.intersect_street_length) as total_street_sqft,
        sum(streets.city_maintains * streets.street_width * streets.intersect_street_length) as total_city_maint_street_sqft,
        sum(streets.intersect_street_length * streets.speed_limit) / sum(streets.intersect_street_length) as avg_speed_limit,
        ST_Union_agg(streets.intersect_geom) as streets_geom,
        ST_Union_agg(case when streets.city_maintains = 1 then streets.intersect_geom else null end) as city_maint_streets_geom

    from {{ ref(overlay_ref) }} {{overlay_alias}}
    left outer join {{ ref(ref_streets_join)}} streets
        on {{overlay_alias}}.{{overlay_name}} = streets.{{overlay_name}}
    group by {{overlay_alias}}.{{overlay_name}},
        {{overlay_alias}}.geom,
        streets.street_year
),

surface_info as (
    select
        {{overlay_alias}}.{{overlay_name}},
        {{overlay_alias}}.geom,
        surfaces.impervious_surface_year,
        
        --sum(surfaces.intersect_impervious_surface_area) as total_intersect_impervious_surface_area,
        sum(case when surfaces.is_people_surface = 1 then surfaces.intersect_impervious_surface_area else 0 end) as total_people_impervious_surface_area,
        sum(case when surfaces.is_vehicle_surface = 1 then surfaces.intersect_impervious_surface_area else 0 end) as total_vehicle_impervious_surface_area

    from {{ ref(overlay_ref) }} {{overlay_alias}}
    left outer join {{ ref('int_surfaces_join_' ~ overlay_alias) }} surfaces
        on {{overlay_alias}}.{{overlay_name}} = surfaces.{{overlay_name}}
    group by {{overlay_alias}}.{{overlay_name}},
        {{overlay_alias}}.geom,
        surfaces.impervious_surface_year
)

select
    parcel_info.{{overlay_name}},
    parcel_info.parcel_year as year_number,
    {% set display_geom_expr = 'parcel_info.' ~ (display_geom_col if display_geom_col else 'geom') %}
    {{display_geom_expr}} as geom,
    st_transform({{display_geom_expr}}, '{{ var("madison_crs") }}', 'EPSG:4326', always_xy := true) as geom_4326,
    ST_AsGeoJSON(ST_SimplifyPreserveTopology(st_transform({{display_geom_expr}}, '{{ var("madison_crs") }}', 'EPSG:4326', always_xy := true), 0.00001)) as geom_4326_geojson,
    parcel_info.total_parcels,
    parcel_info.total_bedrooms,
    parcel_info.total_land_value,
    parcel_info.total_improvement_value,
    parcel_info.total_value,
    parcel_info.total_net_taxes,
    parcel_info.total_taxes,
    parcel_info.total_dwelling_units,
    parcel_info.total_area,
    parcel_info.current_total_land_value_city,
    parcel_info.current_total_value_city,
    parcel_info.total_net_taxes_city,

    parcel_info.total_net_taxes / nullif(parcel_info.total_value, 0) as tax_rate,
    parcel_info.total_net_taxes / nullif(parcel_info.total_area, 0) as net_taxes_per_sqft_lot,
    parcel_info.total_taxes / nullif(parcel_info.total_area, 0) as total_taxes_per_sqft_lot,
    parcel_info.total_land_value / nullif(parcel_info.total_area, 0) as land_value_per_sqft_lot,
    parcel_info.total_land_value / nullif(parcel_info.total_value, 0) as land_share_property,
    parcel_info.total_land_value / nullif(parcel_info.current_total_land_value_city, 0) as land_share_city,
    parcel_info.total_value / nullif(parcel_info.current_total_value_city, 0) as total_share_city,
    land_share_city / nullif(total_share_city, 0) as land_total_ratio_city,
    total_share_city / nullif(land_share_city, 0) as land_value_alignment_index,
    land_share_city * parcel_info.total_net_taxes_city as land_value_shift_taxes,

    street_info.total_street_sqft,
    street_info.total_city_maint_street_sqft,
    street_info.avg_speed_limit,
    street_info.streets_geom,
    street_info.city_maint_streets_geom,

    surface_info.total_people_impervious_surface_area,
    surface_info.total_vehicle_impervious_surface_area,
    surface_info.total_people_impervious_surface_area / nullif(surface_info.total_vehicle_impervious_surface_area,0) as people_to_vehicle_surface_ratio,

    parcel_info.total_taxes / street_info.total_city_maint_street_sqft as taxes_per_city_maint_street_sqft,
    surface_info.total_people_impervious_surface_area / nullif(total_dwelling_units, 0) as people_surface_area_per_dwelling_unit,
    surface_info.total_vehicle_impervious_surface_area / nullif(total_dwelling_units, 0) as vehicle_surface_area_per_dwelling_unit,

    {% for col in extra_cols %}
    overlay_attributes.{{ col }},
    {% endfor %}
    -- Latest ACS release, the same for every year_number
    census.* exclude (overlay_type, overlay_name)

from parcel_info
left outer join street_info
    on parcel_info.{{overlay_name}} = street_info.{{overlay_name}}
    and parcel_info.parcel_year = street_info.street_year
left outer join surface_info
    on parcel_info.{{overlay_name}} = surface_info.{{overlay_name}}
    and parcel_info.parcel_year = surface_info.impervious_surface_year
{% if extra_cols %}
left outer join {{ ref(overlay_ref) }} overlay_attributes
    on parcel_info.{{overlay_name}} = overlay_attributes.{{overlay_name}}
{% endif %}
left outer join {{ ref('int_census_overlay_metrics') }} census
    on census.overlay_type = '{{ overlay_alias }}'
    and parcel_info.{{overlay_name}} = census.overlay_name

{% endmacro %}