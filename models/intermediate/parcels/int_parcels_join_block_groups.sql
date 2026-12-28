{{
    config(
        tags=['parcels', 'census', 'monthly']
    )
}}

{{ apply_overlay_to_parcels('stg_census_block_groups','block_groups','block_group_geoid') }}
