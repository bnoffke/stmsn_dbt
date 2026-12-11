{{
    config(
        tags=['parcels', 'monthly']
    )
}}

with bronze as (
    -- Numeric types are pinned to stg_parcels.yml: bronze infers int vs double
    -- per load, and a full refresh would otherwise carry that into the marts.
    select
        cast(objectid as bigint) as obj_id,
        parcel as parcel_id,
        x_ref_parcel as site_parcel_id,
        address as parcel_address,
        epoch_ms(CAST(date_parcel_changed AS BIGINT)) as date_parcel_changed,
        property_class,
        property_use,
        cast(assessment_area as bigint) as assessment_area,
        area_name,
        more_than_one_build,
        home_style,
        cast(year_built as bigint) as year_built,
        cast(bedrooms as bigint) as bedrooms,
        cast(full_baths as double) as full_baths,
        cast(half_baths as bigint) as half_baths,
        cast(total_living_area as bigint) as total_living_area,
        cast(first_floor as bigint) as first_floor,
        cast(second_floor as bigint) as second_floor,
        cast(third_floor as bigint) as third_floor,
        cast(above_third_floor as bigint) as above_third_floor,
        cast(finished_attic as bigint) as finished_attic,
        cast(basement as bigint) as basement,
        cast(finished_basement as bigint) as finished_basement,
        exterior_wall1 as exterior_wall_1,
        exterior_wall2 as exterior_wall_2,
        cast(fireplaces as bigint) as fireplaces,
        central_air,
        partial_assessed,
        assessed_by_state,
        cast(current_land as bigint) as current_land_value,
        cast(current_impr as bigint) as current_improvement_value,
        cast(current_total as bigint) as current_total_value,
        cast(previous_land as bigint) as previous_land_value,
        cast(previous_impr as bigint) as previous_improvement_value,
        cast(previous_total as bigint) as previous_total_value,
        cast(net_taxes as double) as net_taxes,
        cast(special_assmnt as bigint) as special_assessment,
        cast(other_charges as bigint) as other_charges,
        cast(total_taxes as double) as total_taxes,
        cast(lot_size as double) as lot_size,
        frontage_street,
        water_frontage,
        cast(tif_district as bigint) as tif_district,
        tax_school_dist,
        elementary_school,
        middle_school,
        high_school,
        cast(ward as double) as ward,
        cast(state_assembly_district as double) as state_assembly_district,
        refuse_district,
        refuse_url,
        cast(previous_land2 as bigint) as previous_land_2,
        cast(previous_impr2 as bigint) as previous_impr_2,
        cast(previous_total2 as bigint) as previous_total_2,
        cast(alder_district as double) as alder_district,
        epoch_ms(cast(assessment_change_date as bigint)) as assessment_change_date,
        cast(building_district as double) as building_district,
        capitol_fire_district,
        epoch_ms(cast(date_added as bigint)) as date_added,
        cast(deed_page as bigint) as deed_page,
        cast(deed_restriction as bigint) as deed_restriction,
        cast(deed_volume as bigint) as deed_volume,
        cast(electrical_district as double) as electrical_district,
        cast(env_health_district as double) as env_health_district,
        exemption_type,
        cast(fire_district as double) as fire_district,
        cast(flood_plain as bigint) as flood_plain,
        cast(heating_district as double) as heating_district,
        cast(illegal_land_division as bigint) as illegal_land_division,
        cast(landscape_buffer as bigint) as landscape_buffer,
        local_historical_dist,
        cast(lot_depth as double) as lot_depth,
        cast(lot_number as bigint) as lot_number,
        lot_type1 as lot_type_1,
        lot_type2 as lot_type_2,
        cast(lot_width as double) as lot_width,
        cast(national_historical_dist as bigint) as national_historical_dist,
        owner_occupied,
        epoch_ms(cast(parcel_change_date as bigint)) as parcel_change_date,
        parcel_code,
        pending,
        planning_district,
        cast(plumbing_district as double) as plumbing_district,
        police_district,
        cast(police_sector as double) as police_sector,
        previous_class,
        cast(property_use_code as bigint) as property_use_code,
        railroad_frontage,
        cast(senate_district as double) as senate_district,
        cast(supervisor_district as double) as supervisor_district,
        cast(total_dwelling_units as bigint) as total_dwelling_units,
        type_water_frontage,
        zoning_all,
        cast(house_nbr as bigint) as house_nbr,
        street_dir,
        street_name,
        street_type,
        unit,
        epoch_ms(cast(property_change_date as bigint)) as property_change_date,
        cast(max_construction_year as bigint) as max_construction_year,
        cast(x_coord as double) as x_coord,
        cast(y_coord as double) as y_coord,
        ST_MakeValid(geometry) as geom,
        cast(year as bigint) as parcel_year
    from {{ source('arcgis','madison_parcels') }}
),

backfill as (
    -- Written from a legacy fact_parcels.parquet whose GeoParquet metadata defaulted
    -- to OGC:CRS84; the coordinates are actually madison_crs, matching bronze.
    select * exclude (
        alder_district_name,
        area_plan_name,
        current_total_land_value_city,
        current_total_value_city,
        full_address,
        geom_4326,
        land_share_city,
        land_share_property,
        land_total_ratio_city,
        land_value_alignment_index,
        land_value_per_sqft_lot,
        land_value_shift_taxes,
        net_taxes_per_sqft_lot,
        tax_rate,
        total_net_taxes_city,
        total_share_city,
        total_taxes_per_sqft_lot
    )
    replace (st_setcrs(geom, '{{ var("madison_crs") }}') as geom)
    -- The backfill kept the raw bronze names; match the aliases above so
    -- `union all by name` lines them up instead of leaving 2025 null.
    rename (
        previous_land as previous_land_value,
        previous_impr as previous_improvement_value,
        previous_total as previous_total_value
    )
    from {{ source('backfill', 'madison_parcels_backfill') }}
)

select * from bronze
union all by name
select * from backfill
