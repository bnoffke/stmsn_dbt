{{ config(severity='warn') }}

{#-
  The state assesses manufacturing parcels and sends values late; before the
  tax roll lands, the latest year can carry Manufacturing parcels with no
  value at all. Anything that re-spreads the levy over assessed value (the
  wi-lvt-designer split-rate model, for one) would drop them silently.
  Warn-only: it clears itself once the roll for the year is loaded.
-#}

select parcel_id, parcel_year, current_land_value, current_improvement_value
from {{ ref('fact_parcels') }}
where property_class = 'Manufacturing'
    and coalesce(current_land_value, 0) + coalesce(current_improvement_value, 0) <= 0
    and parcel_year = (select max(parcel_year) from {{ ref('fact_parcels') }})
