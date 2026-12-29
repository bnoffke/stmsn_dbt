{#
  Splits homes by the size of their building, for summaries by housing type.
  The multi-unit bands are the ones the Census Bureau uses for units in
  structure (B25024, B25032). Null for parcels that aren't housing, for
  apartment parcels with no dwelling units of their own, and for homes in
  mixed-use buildings, whose tax can't be told apart from the shops'.

  Arguments are SQL expressions: a use_group value and a dwelling unit count.
#}

{% macro housing_type(use_group, dwelling_units) -%}
    case
        when {{ use_group }} in ('Single-family', 'Condo') then {{ use_group }}
        when {{ use_group }} not in ('2-3 unit', 'Apartment') or coalesce({{ dwelling_units }}, 0) < 2 then null
        when {{ dwelling_units }} = 2 then '2 units'
        when {{ dwelling_units }} <= 4 then '3-4 units'
        when {{ dwelling_units }} <= 9 then '5-9 units'
        when {{ dwelling_units }} <= 19 then '10-19 units'
        when {{ dwelling_units }} <= 49 then '20-49 units'
        else '50+ units'
    end
{%- endmacro %}
