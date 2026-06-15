{{
    config(
        materialized='table',
        cluster_by=['claim_date', 'member_id']
    )
}}

with member_claims as (

    select * from {{ ref('int_member_claims') }}

),

dim_members as (

    select member_id, member_key
    from {{ ref('dim_members') }}

),

dim_providers as (

    select provider_id
    from {{ ref('dim_providers') }}

),

final as (

    select
        -- grain: one row per claim line
        mc.claim_id,

        -- foreign keys
        dm.member_key,
        mc.member_id,
        mc.provider_id,
        mc.plan_id,

        -- dates
        mc.claim_date,
        mc.service_start_date,
        mc.service_end_date,
        mc.paid_date,

        -- claim attributes
        mc.claim_status,
        mc.claim_type,
        mc.diagnosis_code_primary,
        mc.procedure_code,
        mc.units_of_service,
        mc.claim_age_days,

        -- financials: stored as decimal dollars for BI consumption
        {{ cents_to_dollars('mc.claim_amount_cents')  }}  as claim_amount,
        {{ cents_to_dollars('mc.paid_amount_cents')   }}  as paid_amount,
        {{ cents_to_dollars('mc.denied_amount_cents') }}  as denied_amount,

        -- derived measures
        {{ cents_to_dollars('mc.claim_amount_cents') }} -
        {{ cents_to_dollars('mc.paid_amount_cents')  }}  as adjustment_amount,

        case
            when mc.claim_status = 'DENIED'  then true
            else false
        end as is_denied,

        case
            when mc.paid_amount_cents > 0 then true
            else false
        end as is_paid,

        -- member demographics at claim time (denormalised for query performance)
        mc.member_full_name,
        mc.member_date_of_birth,
        mc.member_gender,
        mc.member_state,
        mc.member_age_at_service,

        mc.loaded_at

    from member_claims mc
    left join dim_members   dm on mc.member_id   = dm.member_id
    left join dim_providers dp on mc.provider_id = dp.provider_id

)

select * from final
