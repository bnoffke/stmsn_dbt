{{
    config(
        tags=['streets', 'census', 'monthly']
    )
}}

{{ apply_overlay_to_streets('stg_census_block_groups','block_groups','block_group_geoid') }}
