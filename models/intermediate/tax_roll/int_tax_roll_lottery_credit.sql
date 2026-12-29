{{ config(
    tags=["tax_roll", "parcels", "yearly", "monthly"]
) }}

{#-
  Which parcels got Wisconsin's lottery and gaming credit, which only an
  owner's primary residence can claim. The roll doesn't list it, but it can be
  read from the credits it nets out of each bill:

    gross_tax - net_tax = school levy credit   a rate on assessed value, set by district
                        + first dollar credit  under $110, any parcel with a building
                        + lottery credit       about $200 to $300 more

  Take off the school levy credit and what is left falls into two groups with
  almost nothing between them. The district's rate is read off its most valuable
  built parcels, where the flat credits are negligible.
-#}

with bills as (
    select
        roll.parcel_id,
        roll.tax_year,
        parcels.tax_school_dist,
        roll.total_assessed_value::double as assessed_value,
        roll.assessed_value_improvement::double as improvement_value,
        (roll.gross_tax - roll.net_tax)::double as total_credits
    from {{ ref('fact_tax_roll') }} roll
    inner join {{ ref('int_parcels') }} parcels
        on roll.parcel_id = parcels.parcel_id
        and roll.tax_year = parcels.parcel_year
    where roll.gross_tax > 0
        and roll.total_assessed_value > 0
),

largest as (
    select *
    from bills
    where improvement_value > 0
        and tax_school_dist is not null
    qualify row_number() over (
        partition by tax_year, tax_school_dist order by assessed_value desc, parcel_id
    ) <= 15
),

school_levy_credit as (
    select
        tax_year,
        tax_school_dist,
        median(total_credits / assessed_value) as credit_rate
    from largest
    group by tax_year, tax_school_dist
    -- Too few parcels to read a rate from: leave the flag null
    having count(*) >= 10
)

select
    bills.parcel_id,
    bills.tax_year,
    bills.total_credits - school_levy_credit.credit_rate * bills.assessed_value as flat_credits,
    flat_credits > {{ var('lottery_credit_min_flat_credits') }} as has_lottery_credit
from bills
inner join school_levy_credit
    on bills.tax_year = school_levy_credit.tax_year
    and bills.tax_school_dist = school_levy_credit.tax_school_dist
