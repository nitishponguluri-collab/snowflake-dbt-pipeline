-- Singular test: fails if any claim has a negative billed amount.
-- Negative claim_amount_cents indicates a data quality issue in the source system.
select
    claim_id,
    claim_amount_cents
from {{ ref('stg_claims') }}
where claim_amount_cents < 0
