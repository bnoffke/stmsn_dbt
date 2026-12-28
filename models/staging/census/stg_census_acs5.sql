{{ config(
    tags=['census', 'monthly']
)}}

{#- Every loaded release. Filter acs_vintage; see docs/_docs_census.md before
    comparing releases. -#}

{% for geography in ['block_group', 'tract', 'area'] %}
select
    '{{ geography }}' as geography,
    geoid,
    name as area_name,
    year as acs_vintage,
    table_id,
    variable,
    label,
    estimate,
    -- '*****': controlled to an official count, so no sampling error
    case when moe_annotation = '*****' then 0 else moe end as moe
from {{ source('census', 'dane_acs5_' ~ geography) }}
{% if not loop.last %}union all{% endif %}
{% endfor %}
