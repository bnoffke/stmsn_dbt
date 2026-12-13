{% docs zoning_codes %}
The parcel's zoning districts parsed from `zoning_all` into a sorted, de-duplicated,
upper-cased list (e.g. `[SR-C1, WP-12]`).

The source string's order is not stable between years (`SR-C1, WP-12` one year can be
`WP-12, SR-C1` the next), so comparing raw `zoning_all` strings overstates rezoning by
about 4x. Compare these lists instead: `a <> b` for "changed", and
`list_filter(b, lambda s: not list_contains(a, s))` for "codes added".
{% enddocs %}

{% docs base_zoning_codes %}
`zoning_codes` with overlay districts removed: `WP-*` (wellhead protection), `HIS-*`
(historic districts) and `W` (wetland). What's left is the base district(s), such as
`SR-C1`, `TR-V2`, `PD` or `CC-T`. A split-zoned parcel has more than one.
{% enddocs %}

{% docs base_zoning %}
`base_zoning_codes` joined with `', '` (null when there are none). Because the list is
sorted, the string is stable across years, so "did the base zoning change?" is a plain
comparison. Most real rezonings are `PD` changing to a standard district.
{% enddocs %}

{% docs is_buildable_vacant %}
True for residential land that could take a house today:

```sql
property_class = 'Residential'
and property_use = 'Vacant'
and coalesce(current_improvement_value, 0) = 0
and lot_size >= var('buildable_min_lot_sqft')            -- 5,000 sqft
and current_land_value >= var('buildable_min_land_value') -- $50,000
```

`property_use = 'Vacant'` alone mixes very different groups. Of the residential
vacant, unimproved parcels in 2026:

| Group | Count | Typical bill |
|---|---|---|
| Slivers, outlots, remnants (land < $50k or lot < 2,000 sqft) | ~790 | $2–$26 |
| Buildable lots that were also vacant in 2025 | 415 | ~$2,000 |
| Newly platted from vacant land (about $100 of land in 2025) | 16 | $2 → ~$2,500 |
| Newly platted from agricultural land | 58 | |

The flag is true for all 492 buildable lots in 2026, newly platted ones included. For
tax comparisons use `fact_parcels_yoy` and exclude `is_newly_platted` and `use_changed`:
that leaves the 415, whose median net tax rose 26.7% (vs 3.6% for improved residential).

Why each condition:

- **Current-year land value, not prior-year.** Filtering on last year's value drops
  exactly the lots whose value jumped past the threshold this year, which understates
  the increase (19% vs 27% at the median in 2026).
- **Lot size alone is not enough.** About 380 lots of 5,000+ sqft have land under
  $50k: stormwater outlots, unbuildable remnants, large cheap parcels.
- **Improvement value as well as `property_use`.** A few parcels are still tagged
  `Vacant` while carrying hundreds of thousands in improvements (new construction not
  yet reclassified). A warn-level test on `fact_parcels` lists them.
- **Caveat: `lot_size = 0` for non-site parcels** (`parcel_id <> site_parcel_id`, e.g.
  condo units; see `int_parcels_fix_lot_size`). About 15 vacant parcels with $50k+ of land
  are excluded for this reason.
{% enddocs %}

{% docs prev_is_buildable_vacant %}
`is_buildable_vacant` for the same parcel in the prior year. Null when the parcel has no
prior-year row.
{% enddocs %}

{% docs is_newly_platted %}
True when last year's land value was at most `var('platted_max_prev_land_value')`
($1,000; raw acreage is typically about $100) and this year's is at least
`var('buildable_min_land_value')` ($50,000). That is a platting event, not a revaluation:
the tax change can be ~100,000% and swamps any aggregate, so exclude these rows from
year-over-year tax comparisons.

There is a softer version of the same effect: partially finished plats stepped up from
$25k–$47k to $67k–$129k. A ratio rule could catch those, but the threshold is a judgment
call and is deliberately not encoded here.
{% enddocs %}

{% docs vacant_context %}
What surrounds a vacant parcel, from every parcel within `var('vacant_context_radius_ft')`
(500 ft) in the same year:

```sql
case
  when nearby_built < 5                          -- vacant_context_min_built
    or nearby_vacant >= nearby_built
    or nearby_new_built / nearby_built >= 0.5    -- vacant_context_new_share
                                                 then 'subdivision_edge'
  when nearby_built_median_year_built < 2000     -- vacant_context_infill_max_median_year
    and nearby_vacant <= 3                       -- vacant_context_infill_max_vacant
                                                 then 'infill'
  else                                                'transitional'
end
```

- **subdivision_edge**: lots in new or growing subdivisions that builders will develop
  anyway, at the west, southwest and northeast edges.
- **infill**: scattered lots in established neighborhoods, the policy-relevant group for
  land-value-tax arguments.
- **transitional**: everything in between.

For the 415 buildable lots vacant in both 2025 and 2026 (newly platted excluded) the split
is 238 subdivision_edge / 80 transitional / 98 infill. Typical values per group are about
24 / 6 / 1 vacant neighbors, 6 / 31 / 32 built neighbors, and neighbors' median year built of
2025 / 2000 / 1963. Newly platted lots are
almost all subdivision_edge.

The thresholds were tuned by eye against the map. Spot-check borderline cases before
treating the labels as authoritative. `vacant_context_new_build_since` (2015) is an
absolute year: revisit it as the data moves forward. Null for parcels that are not
vacant (`property_use = 'Vacant'` with no improvement value).
{% enddocs %}

{% docs nearby_vacant_parcels %}
Count of other parcels within `vacant_context_radius_ft` (500 ft, measured between
`x_coord` / `y_coord`) that have no improvement value. Null for non-vacant parcels.
{% enddocs %}

{% docs nearby_built_parcels %}
Count of other parcels within `vacant_context_radius_ft` (500 ft) that have improvement
value. Null for non-vacant parcels.
{% enddocs %}

{% docs nearby_built_median_year_built %}
Median `year_built` of the improved parcels within `vacant_context_radius_ft` (500 ft),
ignoring missing or zero years. Null for non-vacant parcels.
{% enddocs %}

{% docs nearby_new_built_parcels %}
Count of improved parcels within `vacant_context_radius_ft` (500 ft) built in or after
`vacant_context_new_build_since` (2015). Null for non-vacant parcels.
{% enddocs %}

{% docs has_prev_year %}
True when the parcel also has a row for the prior `parcel_year`. When false, every
`prev_*`, `*_change` and `*_pct_change` column is null.
{% enddocs %}

{% docs use_changed %}
True when `property_use` differs from the prior year, e.g. 316 parcels went from `Vacant`
to built between 2025 and 2026. Comparing those parcels' bills measures construction, not
tax policy, so filter on this explicitly in year-over-year analyses.
{% enddocs %}

{% docs zoning_changed %}
True when the parcel's `zoning_codes` list (overlays included) differs from the prior year.
Order-only differences in `zoning_all` do not count.
{% enddocs %}

{% docs base_zoning_changed %}
True when `base_zoning` (overlays excluded) differs from the prior year.
{% enddocs %}

{% docs zoning_codes_added %}
Zoning codes present this year but not the prior year. Null without a prior year.
{% enddocs %}

{% docs zoning_codes_removed %}
Zoning codes present the prior year but not this year. Null without a prior year.
{% enddocs %}

{% docs yoy_prev_value %}
The same column's value for this parcel in the prior `parcel_year`, as DOUBLE.
{% enddocs %}

{% docs yoy_change %}
Current-year value minus prior-year value. Null without a prior year.
{% enddocs %}

{% docs yoy_pct_change %}
`(current - prior) / prior`, as a fraction (0.27 = +27%). Null without a prior year or
when the prior value is zero. Exclude `is_newly_platted` rows before aggregating.
{% enddocs %}
