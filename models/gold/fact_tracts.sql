{{
    config(
        tags=['census', 'monthly'],
        unique_key='year_number',
        partition_by='year_number'
    )
}}

{{ generate_fact_overlay('int_census_tracts','tracts','tract_geoid',
                         extra_cols=['tract_name', 'pct_population_in_city']) }}
