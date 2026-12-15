{{
    config(
        tags=['area_plans', 'monthly'],
        unique_key='year_number',
        partition_by='year_number',
        post_hook="{{ web_asset_areas('area_plans', 'area_plan_name') }}"
    )
}}

{{ generate_fact_overlay('stg_area_plans','area_plans','area_plan_name') }}