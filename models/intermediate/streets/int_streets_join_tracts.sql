{{
    config(
        tags=['streets', 'census', 'monthly']
    )
}}

{{ apply_overlay_to_streets('stg_census_tracts','tracts','tract_geoid') }}
