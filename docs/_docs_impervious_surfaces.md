{% docs impervious_surface_id %}
Unique identifier for an individual impervious surface polygon, sourced from the originating dataset's object ID.
{% enddocs %}

{% docs impervious_surface_year %}
The year associated with the impervious surface dataset snapshot, used to track changes in paved and covered area over time.
{% enddocs %}

{% docs surface_type %}
Categorical description of the surface as published by the source dataset: Streets, Alleys, Driveways, Parking, Unpaved Parking, Sidewalks, Playground, Sloped Roof, Flat Roof, Water Body Areas, Undeveloped Areas, Other Pervious Areas, Landscaped Areas, Isolated Areas, or Other Impervious Areas.
{% enddocs %}

{% docs surface_category %}
Commonsense grouping of surface_type into one of five categories: `vehicle` (Streets, Alleys, Driveways, Parking, Unpaved Parking), `pedestrian` (Sidewalks, Playground), `building` (Sloped Roof, Flat Roof), `pervious` (Water Body Areas, Undeveloped Areas, Other Pervious Areas, Landscaped Areas, Isolated Areas), and `other` (Other Impervious Areas, plus any surface type not yet recognized).
{% enddocs %}

{% docs impervious_surface_area %}
Area in square feet of the full surface polygon, as published by the source dataset. Use intersect_impervious_surface_area instead when the polygon has been clipped to an overlay boundary.
{% enddocs %}

{% docs is_people_surface %}
Boolean flag (1/0) indicating whether the surface primarily serves pedestrians, i.e. surface_category is `pedestrian` (Sidewalks, Playground).
{% enddocs %}

{% docs is_pervious %}
Boolean flag (1/0) indicating whether the surface is actually pervious rather than impervious. The source dataset includes water bodies, landscaped, undeveloped, and other pervious areas alongside the impervious ones; exclude these rows from impervious-area totals.
{% enddocs %}

{% docs is_vehicle_surface %}
Boolean flag (1/0) indicating whether the surface primarily serves vehicle traffic or storage, i.e. surface_category is `vehicle` (Streets, Alleys, Driveways, Parking, Unpaved Parking).
{% enddocs %}

{% docs intersect_impervious_surface_area %}
The area in square feet of an impervious surface polygon that falls within the intersecting overlay polygon, such as an alder district or area plan boundary.
{% enddocs %}
