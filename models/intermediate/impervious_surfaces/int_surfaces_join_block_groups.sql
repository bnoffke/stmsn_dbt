{{
    config(
        tags=['impervious_surfaces', 'census', 'monthly']
    )
}}

{{ apply_overlay_to_surfaces('stg_census_block_groups','block_groups','block_group_geoid') }}
