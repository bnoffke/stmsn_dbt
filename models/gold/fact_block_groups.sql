{{
    config(
        tags=['census', 'monthly'],
        unique_key='year_number',
        partition_by='year_number'
    )
}}

{{ generate_fact_overlay('int_census_block_groups','block_groups','block_group_geoid',
                         extra_cols=['block_group_name', 'pct_population_in_city']) }}
