-- Ad-hoc analysis: monthly claims summary for finance review.
-- Run with: dbt compile --select claims_summary  (then execute the compiled SQL in Snowflake)

select
    date_trunc('month', claim_date)::date   as claim_month,
    claim_type,
    claim_status,
    count(*)                                as claim_count,
    sum(claim_amount)                       as total_billed,
    sum(paid_amount)                        as total_paid,
    sum(denied_amount)                      as total_denied,
    avg(claim_amount)                       as avg_claim_amount,
    sum(case when is_denied then 1 else 0 end) as denied_count,
    round(
        100.0 * sum(case when is_denied then 1 else 0 end) / nullif(count(*), 0),
        2
    )                                       as denial_rate_pct

from {{ ref('fact_claims') }}

where claim_date >= '{{ var("start_date") }}'

group by 1, 2, 3
order by 1 desc, 2, 3
