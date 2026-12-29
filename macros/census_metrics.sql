{#
  The ACS metrics published on every overlay, in column order. Each becomes
  acs_<name> and acs_<name>_moe, plus acs_<name>_share(_moe) when share_of
  names its denominator. After adding one, document it in docs/_docs_census.md.

    variables  ACS codes to add up; never list a subtotal with its own parts
    weight     what a block group is split by: population, housing_units,
               households, owners or renters

  The owner_households_* and renter_households_* breakdowns (building size without
  mobile homes, householder age, race) publish counts only; divide by
  owner_households or renter_households for a share.
#}
{% macro census_metrics() %}
  {{ return([
    {'name': 'population', 'variables': ['B01001_001'], 'weight': 'population'},
    {'name': 'people_of_color', 'weight': 'population', 'share_of': 'population',
     'variables': ['B03002_004', 'B03002_005', 'B03002_006', 'B03002_007', 'B03002_008', 'B03002_009', 'B03002_012']},
    {'name': 'housing_units', 'variables': ['B25002_001'], 'weight': 'housing_units'},
    {'name': 'vacant_units', 'variables': ['B25002_003'], 'weight': 'housing_units', 'share_of': 'housing_units'},
    {'name': 'households', 'variables': ['B25003_001'], 'weight': 'households'},
    {'name': 'owner_households', 'variables': ['B25003_002'], 'weight': 'owners', 'share_of': 'households'},
    {'name': 'renter_households', 'variables': ['B25003_003'], 'weight': 'renters', 'share_of': 'households'},
    {'name': 'zero_vehicle_households', 'variables': ['B25044_003', 'B25044_010'], 'weight': 'households', 'share_of': 'households'},
    {'name': 'workers', 'variables': ['B08301_001'], 'weight': 'population'},
    {'name': 'drove_alone', 'variables': ['B08301_003'], 'weight': 'population', 'share_of': 'workers'},
    {'name': 'transit', 'variables': ['B08301_010'], 'weight': 'population', 'share_of': 'workers'},
    {'name': 'bicycled', 'variables': ['B08301_018'], 'weight': 'population', 'share_of': 'workers'},
    {'name': 'walked', 'variables': ['B08301_019'], 'weight': 'population', 'share_of': 'workers'},
    {'name': 'worked_from_home', 'variables': ['B08301_021'], 'weight': 'population', 'share_of': 'workers'},
    {'name': 'poverty_universe', 'variables': ['C17002_001'], 'weight': 'population'},
    {'name': 'below_poverty', 'variables': ['C17002_002', 'C17002_003'], 'weight': 'population', 'share_of': 'poverty_universe'},
    {'name': 'adults_25_plus', 'variables': ['B15003_001'], 'weight': 'population'},
    {'name': 'bachelors_or_higher', 'weight': 'population', 'share_of': 'adults_25_plus',
     'variables': ['B15003_022', 'B15003_023', 'B15003_024', 'B15003_025']},
    {'name': 'renters_with_rent_burden_known', 'weight': 'renters',
     'variables': ['B25070_002', 'B25070_003', 'B25070_004', 'B25070_005', 'B25070_006', 'B25070_007', 'B25070_008', 'B25070_009', 'B25070_010']},
    {'name': 'rent_burdened', 'weight': 'renters', 'share_of': 'renters_with_rent_burden_known',
     'variables': ['B25070_007', 'B25070_008', 'B25070_009', 'B25070_010']},
    {'name': 'owner_households_1_unit', 'variables': ['B25032_003', 'B25032_004'], 'weight': 'owners'},
    {'name': 'owner_households_2_units', 'variables': ['B25032_005'], 'weight': 'owners'},
    {'name': 'owner_households_3_4_units', 'variables': ['B25032_006'], 'weight': 'owners'},
    {'name': 'owner_households_5_9_units', 'variables': ['B25032_007'], 'weight': 'owners'},
    {'name': 'owner_households_10_19_units', 'variables': ['B25032_008'], 'weight': 'owners'},
    {'name': 'owner_households_20_49_units', 'variables': ['B25032_009'], 'weight': 'owners'},
    {'name': 'owner_households_50_plus_units', 'variables': ['B25032_010'], 'weight': 'owners'},
    {'name': 'owner_households_under_35', 'variables': ['B25007_003', 'B25007_004'], 'weight': 'owners'},
    {'name': 'owner_households_35_64', 'variables': ['B25007_005', 'B25007_006', 'B25007_007', 'B25007_008'], 'weight': 'owners'},
    {'name': 'owner_households_65_plus', 'variables': ['B25007_009', 'B25007_010', 'B25007_011'], 'weight': 'owners'},
    {'name': 'owner_households_black', 'variables': ['B25003B_002'], 'weight': 'owners'},
    {'name': 'owner_households_asian', 'variables': ['B25003D_002'], 'weight': 'owners'},
    {'name': 'owner_households_white_nh', 'variables': ['B25003H_002'], 'weight': 'owners'},
    {'name': 'owner_households_hispanic', 'variables': ['B25003I_002'], 'weight': 'owners'},
    {'name': 'renter_households_1_unit', 'variables': ['B25032_014', 'B25032_015'], 'weight': 'renters'},
    {'name': 'renter_households_2_units', 'variables': ['B25032_016'], 'weight': 'renters'},
    {'name': 'renter_households_3_4_units', 'variables': ['B25032_017'], 'weight': 'renters'},
    {'name': 'renter_households_5_9_units', 'variables': ['B25032_018'], 'weight': 'renters'},
    {'name': 'renter_households_10_19_units', 'variables': ['B25032_019'], 'weight': 'renters'},
    {'name': 'renter_households_20_49_units', 'variables': ['B25032_020'], 'weight': 'renters'},
    {'name': 'renter_households_50_plus_units', 'variables': ['B25032_021'], 'weight': 'renters'},
    {'name': 'renter_households_under_35', 'variables': ['B25007_013', 'B25007_014'], 'weight': 'renters'},
    {'name': 'renter_households_35_64', 'variables': ['B25007_015', 'B25007_016', 'B25007_017', 'B25007_018'], 'weight': 'renters'},
    {'name': 'renter_households_65_plus', 'variables': ['B25007_019', 'B25007_020', 'B25007_021'], 'weight': 'renters'},
    {'name': 'renter_households_black', 'variables': ['B25003B_003'], 'weight': 'renters'},
    {'name': 'renter_households_asian', 'variables': ['B25003D_003'], 'weight': 'renters'},
    {'name': 'renter_households_white_nh', 'variables': ['B25003H_003'], 'weight': 'renters'},
    {'name': 'renter_households_hispanic', 'variables': ['B25003I_003'], 'weight': 'renters'},
  ]) }}
{% endmacro %}


{# Margin of error of a share (Census Bureau formula); when the value under the
   root is negative, fall back to the ratio formula, which adds the terms. #}
{% macro census_share_moe(num, num_moe, den, den_moe) -%}
    sqrt(
        case when {{ num_moe }} ** 2 >= ({{ num }} / nullif({{ den }}, 0) * {{ den_moe }}) ** 2
            then {{ num_moe }} ** 2 - ({{ num }} / nullif({{ den }}, 0) * {{ den_moe }}) ** 2
            else {{ num_moe }} ** 2 + ({{ num }} / nullif({{ den }}, 0) * {{ den_moe }}) ** 2
        end
    ) / nullif({{ den }}, 0)
{%- endmacro %}
