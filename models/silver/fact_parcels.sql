{{ config(
    tags=['parcels', 'monthly'],
    unique_key='parcel_year',
    partition_by='parcel_year',
    post_hook="{{ export_web_asset('parcel_year') }}"
) }}

with parcel_tax_roll as ( 
    select parcels.* exclude(current_total_value, current_land_value, current_improvement_value, net_taxes, total_taxes),
        coalesce(tax_roll.total_assessed_value, parcels.current_total_value) as current_total_value,
        coalesce(tax_roll.assessed_value_land, parcels.current_land_value) as current_land_value,
        coalesce(tax_roll.assessed_value_improvement, parcels.current_improvement_value) as current_improvement_value,
        coalesce(tax_roll.net_tax, parcels.net_taxes) as net_taxes,
        coalesce(tax_roll.gross_tax, parcels.total_taxes) as total_taxes,
        tax_roll.parcel_id is not null as in_tax_roll

    from {{ ref('int_parcels') }} parcels
    left outer join {{ ref('fact_tax_roll') }} tax_roll
        on parcels.parcel_id = tax_roll.parcel_id
        and parcels.parcel_year = tax_roll.tax_year
)

select parcels.*,
    net_taxes / nullif(current_total_value, 0) as tax_rate,
    net_taxes / nullif(lot_size, 0) as net_taxes_per_sqft_lot,
    total_taxes / nullif(lot_size, 0) as total_taxes_per_sqft_lot,
    current_land_value / nullif(lot_size, 0) as land_value_per_sqft_lot,
    sum(net_taxes) over (partition by parcels.parcel_year) as total_net_taxes_city,
    sum(current_land_value) over (partition by parcels.parcel_year) as current_total_land_value_city,
    sum(current_total_value) over (partition by parcels.parcel_year) as current_total_value_city,
    current_land_value / nullif(current_total_value, 0) as land_share_property,
    current_land_value /  nullif(current_total_land_value_city, 0) as land_share_city,
    current_total_value / nullif(current_total_value_city, 0) as total_share_city,
    land_share_city / nullif(total_share_city, 0) as land_total_ratio_city,
    total_share_city / nullif(land_share_city, 0) as land_value_alignment_index,
    land_share_city * total_net_taxes_city as land_value_shift_taxes,
    -- always_xy: store [lon, lat], the order web maps and GeoJSON expect
    st_transform(geom, '{{ var("madison_crs") }}', 'EPSG:4326', always_xy := true) as geom_4326,
    TRIM(
            CONCAT(
                CAST(house_nbr AS VARCHAR),
                CASE WHEN street_dir IS NOT NULL AND street_dir != '' THEN ' ' || street_dir ELSE '' END,
                ' ', street_name,
                CASE WHEN street_type IS NOT NULL AND street_type != '' THEN ' ' || street_type ELSE '' END,
                CASE WHEN unit IS NOT NULL AND unit != '' THEN ' Unit ' || CAST(unit AS VARCHAR) ELSE '' END
            )
        ) AS full_address,
    {{ use_group('parcels.property_class', 'parcels.property_use',
                 'parcels.total_dwelling_units', 'parcels.current_improvement_value') }} as use_group,
    {{ housing_type('use_group', 'parcels.total_dwelling_units') }} as housing_type,
    lottery_credit.has_lottery_credit,
    area_plans.area_plan_name,
    alder_districts.alder_district_name,
    block_groups.block_group_geoid,
    left(block_groups.block_group_geoid, 11) as tract_geoid,
    coalesce(
        parcels.property_class = 'Residential'
        and parcels.property_use = 'Vacant'
        and coalesce(parcels.current_improvement_value, 0) = 0
        and parcels.lot_size >= {{ var('buildable_min_lot_sqft') }}
        and parcels.current_land_value >= {{ var('buildable_min_land_value') }},
        false
    ) as is_buildable_vacant,
    vacant_context.vacant_context,
    vacant_context.nearby_vacant_parcels,
    vacant_context.nearby_built_parcels,
    vacant_context.nearby_built_median_year_built,
    vacant_context.nearby_new_built_parcels
from parcel_tax_roll parcels
left outer join {{ ref('int_parcels_join_area_plans') }} area_plans
    on parcels.parcel_id = area_plans.parcel_id
    and parcels.parcel_year = area_plans.parcel_year
    and area_plans.intersect_rank = 1
left outer join {{ ref('int_parcels_join_alder_districts') }} alder_districts
    on parcels.parcel_id = alder_districts.parcel_id
    and parcels.parcel_year = alder_districts.parcel_year
    and alder_districts.intersect_rank = 1
left outer join {{ ref('int_parcels_join_block_groups') }} block_groups
    on parcels.parcel_id = block_groups.parcel_id
    and parcels.parcel_year = block_groups.parcel_year
    and block_groups.intersect_rank = 1
left outer join {{ ref('int_tax_roll_lottery_credit') }} lottery_credit
    on parcels.parcel_id = lottery_credit.parcel_id
    and parcels.parcel_year = lottery_credit.tax_year
left outer join {{ ref('int_parcels_vacant_context') }} vacant_context
    on parcels.parcel_id = vacant_context.parcel_id
    and parcels.parcel_year = vacant_context.parcel_year
{% if is_incremental() %}
where parcels.parcel_year >= (select max(parcel_year) from {{ this }})
{% endif %}
-- Spatial (Hilbert) order clusters nearby parcels into the same parquet row
-- groups, so readers filtering by area (e.g. on x_coord / y_coord) can skip
-- most of the file. Row group size is set in ducklake_options().
order by parcels.parcel_year,
    st_hilbert(parcels.geom, (select st_extent(st_extent_agg(geom)) from parcel_tax_roll))
