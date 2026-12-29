{#- The credit is inferred (int_tax_roll_lottery_credit), so check that bills still
    fall into two groups, with fewer than 1 in 1,000 near the cutoff. -#}

{%- set cutoff = var('lottery_credit_min_flat_credits') %}

select
    tax_year,
    count(*) as bills,
    count(*) filter (abs(flat_credits - {{ cutoff }}) < 50) as near_cutoff
from {{ ref('int_tax_roll_lottery_credit') }}
group by tax_year
having near_cutoff > bills * 0.001
