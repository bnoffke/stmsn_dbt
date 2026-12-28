{{
    config(
        tags=['impervious_surfaces', 'census', 'monthly']
    )
}}

{{ apply_overlay_to_surfaces('stg_census_tracts','tracts','tract_geoid') }}
