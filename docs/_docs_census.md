# Census (ACS) metrics

How census data is attached to overlays, and how to read it.

- **Source.** Estimates are from the ACS 5-year release set by `acs5_vintage`. They
  are averages over five years from a sample, not counts for one date.
- **Tracts and block groups** carry the published values.
- **Districts and plans** add up block groups. One that crosses a boundary is split by
  where its people, homes, households, owners or renters lived in the 2020 census
  blocks. In testing this put the city within 0.3% of its published population;
  splitting by land area was 3% low and by parcel dwelling units 5% high.
- **Margins** combine as the root of the sum of squares. Against published tract
  margins this runs somewhat wide (medians 2% to 30%, by metric), so it is cautious.
- **Comparing two areas.** A difference is significant when
  `abs(b - a) / sqrt((moe_a/1.645)^2 + (moe_b/1.645)^2) > 1.645`.
- **Area plans** reach past the city line, so their total is above the city's.
- **Trends.** Do not compare releases straight from `stg_census_acs5`: 2014 and 2019
  use older boundaries. See `docs/census.md` in stmsn-ingest.

{% docs acs_vintage %}
Final year of the ACS 5-year release (2024 covers 2020-2024). Every `year_number` carries the same release, so census columns do not change between years.
{% enddocs %}

{% docs acs_population %}
Residents. ACS 5-year estimate; see `acs_population_moe` for its margin.
{% enddocs %}

{% docs acs_people_of_color %}
Residents who are Hispanic or Latino or any race other than White alone. ACS 5-year estimate; see `acs_people_of_color_moe` for its margin.
{% enddocs %}

{% docs acs_people_of_color_share %}
`acs_people_of_color` divided by `acs_population`, from 0 to 1.
{% enddocs %}

{% docs acs_housing_units %}
Housing units, occupied or vacant. ACS 5-year estimate; see `acs_housing_units_moe` for its margin.
{% enddocs %}

{% docs acs_vacant_units %}
Vacant housing units, including seasonal ones and those between tenants. ACS 5-year estimate; see `acs_vacant_units_moe` for its margin.
{% enddocs %}

{% docs acs_vacant_units_share %}
`acs_vacant_units` divided by `acs_housing_units`, from 0 to 1.
{% enddocs %}

{% docs acs_households %}
Occupied housing units (households). ACS 5-year estimate; see `acs_households_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households %}
Households that own their home. ACS 5-year estimate; see `acs_owner_households_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_share %}
`acs_owner_households` divided by `acs_households`, from 0 to 1.
{% enddocs %}

{% docs acs_renter_households %}
Households that rent their home. ACS 5-year estimate; see `acs_renter_households_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_share %}
`acs_renter_households` divided by `acs_households`, from 0 to 1.
{% enddocs %}

{% docs acs_zero_vehicle_households %}
Households with no vehicle available. ACS 5-year estimate; see `acs_zero_vehicle_households_moe` for its margin.
{% enddocs %}

{% docs acs_zero_vehicle_households_share %}
`acs_zero_vehicle_households` divided by `acs_households`, from 0 to 1.
{% enddocs %}

{% docs acs_workers %}
Workers aged 16 and over, the base for the commute shares. ACS 5-year estimate; see `acs_workers_moe` for its margin.
{% enddocs %}

{% docs acs_drove_alone %}
Workers who usually drive to work alone. ACS 5-year estimate; see `acs_drove_alone_moe` for its margin.
{% enddocs %}

{% docs acs_drove_alone_share %}
`acs_drove_alone` divided by `acs_workers`, from 0 to 1.
{% enddocs %}

{% docs acs_transit %}
Workers who usually take public transportation to work. ACS 5-year estimate; see `acs_transit_moe` for its margin.
{% enddocs %}

{% docs acs_transit_share %}
`acs_transit` divided by `acs_workers`, from 0 to 1.
{% enddocs %}

{% docs acs_bicycled %}
Workers who usually bike to work. ACS 5-year estimate; see `acs_bicycled_moe` for its margin.
{% enddocs %}

{% docs acs_bicycled_share %}
`acs_bicycled` divided by `acs_workers`, from 0 to 1.
{% enddocs %}

{% docs acs_walked %}
Workers who usually walk to work. ACS 5-year estimate; see `acs_walked_moe` for its margin.
{% enddocs %}

{% docs acs_walked_share %}
`acs_walked` divided by `acs_workers`, from 0 to 1.
{% enddocs %}

{% docs acs_worked_from_home %}
Workers who usually work from home. ACS 5-year estimate; see `acs_worked_from_home_moe` for its margin.
{% enddocs %}

{% docs acs_worked_from_home_share %}
`acs_worked_from_home` divided by `acs_workers`, from 0 to 1.
{% enddocs %}

{% docs acs_poverty_universe %}
People whose poverty status is known, the base for the poverty share. Leaves out people in dorms. ACS 5-year estimate; see `acs_poverty_universe_moe` for its margin.
{% enddocs %}

{% docs acs_below_poverty %}
People with household income below the poverty line. Includes students living off campus, which raises it near UW. ACS 5-year estimate; see `acs_below_poverty_moe` for its margin.
{% enddocs %}

{% docs acs_below_poverty_share %}
`acs_below_poverty` divided by `acs_poverty_universe`, from 0 to 1.
{% enddocs %}

{% docs acs_adults_25_plus %}
Adults aged 25 and over, the base for the education share. ACS 5-year estimate; see `acs_adults_25_plus_moe` for its margin.
{% enddocs %}

{% docs acs_bachelors_or_higher %}
Adults aged 25 and over with a bachelor's degree or more. ACS 5-year estimate; see `acs_bachelors_or_higher_moe` for its margin.
{% enddocs %}

{% docs acs_bachelors_or_higher_share %}
`acs_bachelors_or_higher` divided by `acs_adults_25_plus`, from 0 to 1.
{% enddocs %}

{% docs acs_renters_with_rent_burden_known %}
Renter households whose rent as a share of income could be computed, the base for the rent burden share. ACS 5-year estimate; see `acs_renters_with_rent_burden_known_moe` for its margin.
{% enddocs %}

{% docs acs_rent_burdened %}
Renter households paying 30% or more of income in gross rent. ACS 5-year estimate; see `acs_rent_burdened_moe` for its margin.
{% enddocs %}

{% docs acs_rent_burdened_share %}
`acs_rent_burdened` divided by `acs_renters_with_rent_burden_known`, from 0 to 1.
{% enddocs %}

{% docs acs_owner_households_1_unit %}
Households that own their home, in houses and townhouses. ACS 5-year estimate; see `acs_owner_households_1_unit_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_2_units %}
Households that own their home, in 2-unit buildings. ACS 5-year estimate; see `acs_owner_households_2_units_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_3_4_units %}
Households that own their home, in 3- and 4-unit buildings. ACS 5-year estimate; see `acs_owner_households_3_4_units_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_5_9_units %}
Households that own their home, in buildings of 5 to 9 units. ACS 5-year estimate; see `acs_owner_households_5_9_units_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_10_19_units %}
Households that own their home, in buildings of 10 to 19 units. ACS 5-year estimate; see `acs_owner_households_10_19_units_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_20_49_units %}
Households that own their home, in buildings of 20 to 49 units. ACS 5-year estimate; see `acs_owner_households_20_49_units_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_50_plus_units %}
Households that own their home, in buildings of 50 or more units. ACS 5-year estimate; see `acs_owner_households_50_plus_units_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_under_35 %}
Households that own their home, with a householder under 35. ACS 5-year estimate; see `acs_owner_households_under_35_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_35_64 %}
Households that own their home, with a householder aged 35 to 64. ACS 5-year estimate; see `acs_owner_households_35_64_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_65_plus %}
Households that own their home, with a householder aged 65 or over. ACS 5-year estimate; see `acs_owner_households_65_plus_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_black %}
Households that own their home, with a Black householder. ACS 5-year estimate; see `acs_owner_households_black_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_asian %}
Households that own their home, with an Asian householder. ACS 5-year estimate; see `acs_owner_households_asian_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_white_nh %}
Households that own their home, with a White, non-Hispanic householder. ACS 5-year estimate; see `acs_owner_households_white_nh_moe` for its margin.
{% enddocs %}

{% docs acs_owner_households_hispanic %}
Households that own their home, with a Hispanic householder, of any race. ACS 5-year estimate; see `acs_owner_households_hispanic_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_1_unit %}
Households that rent their home, in houses and townhouses. ACS 5-year estimate; see `acs_renter_households_1_unit_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_2_units %}
Households that rent their home, in 2-unit buildings. ACS 5-year estimate; see `acs_renter_households_2_units_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_3_4_units %}
Households that rent their home, in 3- and 4-unit buildings. ACS 5-year estimate; see `acs_renter_households_3_4_units_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_5_9_units %}
Households that rent their home, in buildings of 5 to 9 units. ACS 5-year estimate; see `acs_renter_households_5_9_units_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_10_19_units %}
Households that rent their home, in buildings of 10 to 19 units. ACS 5-year estimate; see `acs_renter_households_10_19_units_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_20_49_units %}
Households that rent their home, in buildings of 20 to 49 units. ACS 5-year estimate; see `acs_renter_households_20_49_units_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_50_plus_units %}
Households that rent their home, in buildings of 50 or more units. ACS 5-year estimate; see `acs_renter_households_50_plus_units_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_under_35 %}
Households that rent their home, with a householder under 35. ACS 5-year estimate; see `acs_renter_households_under_35_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_35_64 %}
Households that rent their home, with a householder aged 35 to 64. ACS 5-year estimate; see `acs_renter_households_35_64_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_65_plus %}
Households that rent their home, with a householder aged 65 or over. ACS 5-year estimate; see `acs_renter_households_65_plus_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_black %}
Households that rent their home, with a Black householder. ACS 5-year estimate; see `acs_renter_households_black_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_asian %}
Households that rent their home, with an Asian householder. ACS 5-year estimate; see `acs_renter_households_asian_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_white_nh %}
Households that rent their home, with a White, non-Hispanic householder. ACS 5-year estimate; see `acs_renter_households_white_nh_moe` for its margin.
{% enddocs %}

{% docs acs_renter_households_hispanic %}
Households that rent their home, with a Hispanic householder, of any race. ACS 5-year estimate; see `acs_renter_households_hispanic_moe` for its margin.
{% enddocs %}

{% docs acs_moe %}
Margin of error of the matching estimate at 90% confidence. Covers sampling error only, not the error from splitting block groups across districts or plans.
{% enddocs %}

{% docs acs_share_moe %}
Margin of error of the matching share at 90% confidence, by the Census Bureau formula for proportions. Unreliable when the share is close to 0 or 1.
{% enddocs %}

{% docs acs_median_household_income %}
Median household income in the release's final-year dollars. Published for tracts and block groups. For districts and plans it is estimated from household counts by income bracket (`acs_median_household_income_is_estimated`) and cannot exceed $200,000.
{% enddocs %}

{% docs acs_median_household_income_is_estimated %}
True where the median was estimated from income brackets rather than published. Estimated medians have no margin of error.
{% enddocs %}

{% docs acs_median_gross_rent %}
Median monthly rent plus utilities, as published. Null for districts and plans: medians cannot be added up and rent brackets are not loaded.
{% enddocs %}

{% docs acs_median_home_value %}
Median value of owner-occupied homes as reported by owners, as published. Null for districts and plans.
{% enddocs %}

{% docs acs_median_owner_income %}
Median income of households that own their home, as published for tracts. Null on other overlays: the Census Bureau does not publish it for block groups, and medians cannot be added up.
{% enddocs %}

{% docs acs_median_renter_income %}
Median income of households that rent, as published for tracts. Null on other overlays: the Census Bureau does not publish it for block groups, and medians cannot be added up.
{% enddocs %}

{% docs acs_median_owner_income_city %}
Citywide median income of households that own their home, repeated on every row for comparison.
{% enddocs %}

{% docs acs_median_renter_income_city %}
Citywide median income of households that rent, repeated on every row for comparison.
{% enddocs %}

{% docs acs_unreliable_metrics %}
Names of the count metrics whose standard error is over 30% of the estimate, or whose estimate is zero. Do not rank or compare areas on these.
{% enddocs %}

{% docs pct_population_in_city %}
Share (0 to 1) of the 2020 population inside the City of Madison. Below 1, parcel, tax and street totals cover only the city part while census columns cover the whole area, so do not divide one by the other. Null where nobody lives.
{% enddocs %}

{% docs block_group_geoid %}
12-digit census ID of the 2020 block group. For parcels, the one covering most of the parcel. The first 11 digits are the tract.
{% enddocs %}

{% docs tract_geoid %}
11-digit census ID of the 2020 census tract.
{% enddocs %}

{% docs block_group_name %}
Block group number, unique only within its tract.
{% enddocs %}

{% docs tract_name %}
Census tract name, such as "Tract 14.04".
{% enddocs %}
