{{ config(
    tags=['parcels', 'monthly']
)}}

with parcels as (
    select *,
        {{ zoning_codes('zoning_all') }} as zoning_codes
    from {{ ref('int_parcels_fix_lot_size') }}
)

select *,
    {{ base_zoning_codes('zoning_codes') }} as base_zoning_codes,
    -- sorted list, so the joined string is stable across years
    nullif(array_to_string({{ base_zoning_codes('zoning_codes') }}, ', '), '') as base_zoning
from parcels
