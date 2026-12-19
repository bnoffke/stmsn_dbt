{#
  Buckets a parcel into a broad use group, for summaries that need fewer
  categories than property_use (about 80 values) but more than property_class
  (Residential lumps houses, condos and apartments together). The first match
  wins, so the order below matters:

    Exempt          property_class = 'Exempt'
    Vacant & other  a vacant or parking-lot use, or no improvement value
    Apartment       Apartments, Apartment Sec 42, Condominium -apt
    Single-family   Single family
    Condo           Condominium with at least one dwelling unit (unit-less
                    condo parcels are garages and storage lockers)
    2-3 unit        2 Unit, 3 Unit
    Commercial      any other Commercial or Manufacturing parcel
    Vacant & other  everything else (agricultural, Other, ...)

  Arguments are SQL expressions, so a table without dwelling units or uses
  (e.g. a statewide parcel layer) can pass literals and still get the
  class-level buckets.
#}

{% macro use_group(property_class, property_use, dwelling_units, improvement_value) -%}
    case
        when {{ property_class }} = 'Exempt' then 'Exempt'
        when regexp_matches(coalesce({{ property_use }}, ''), 'vacant|parking lot', 'i')
            or coalesce({{ improvement_value }}, 0) <= 0 then 'Vacant & other'
        when {{ property_use }} in ('Apartments', 'Apartment Sec 42', 'Condominium -apt') then 'Apartment'
        when {{ property_use }} = 'Single family' then 'Single-family'
        when {{ property_use }} = 'Condominium' and coalesce({{ dwelling_units }}, 0) >= 1 then 'Condo'
        when {{ property_use }} in ('2 Unit', '3 Unit') then '2-3 unit'
        when {{ property_class }} in ('Commercial', 'Manufacturing') then 'Commercial'
        else 'Vacant & other'
    end
{%- endmacro %}
