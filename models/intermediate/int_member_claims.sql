{{
    config(
        materialized='incremental',
        unique_key='claim_id',
        on_schema_change='sync_all_columns'
    )
}}

with claims as (

    select * from {{ ref('stg_claims') }}

    {% if is_incremental() %}
        where loaded_at > (select max(loaded_at) from {{ this }})
    {% endif %}

),

members as (

    select * from {{ ref('stg_members') }}

),

joined as (

    select
        -- claim identifiers
        c.claim_id,
        c.member_id,
        c.provider_id,
        c.plan_id,

        -- claim dates
        c.claim_date,
        c.service_start_date,
        c.service_end_date,
        c.paid_date,

        -- claim age in days from service start to claim submission
        datediff('day', c.service_start_date, c.claim_date) as claim_age_days,

        -- claim financials
        c.claim_amount_cents,
        c.paid_amount_cents,
        c.denied_amount_cents,
        c.claim_status,
        c.claim_type,
        c.diagnosis_code_primary,
        c.procedure_code,
        c.units_of_service,

        -- member demographics joined at claim time
        m.member_key,
        m.full_name                  as member_full_name,
        m.date_of_birth              as member_date_of_birth,
        m.gender                     as member_gender,
        m.state                      as member_state,
        m.zip_code                   as member_zip_code,
        m.member_status,

        -- member age at service date for risk analytics
        datediff('year', m.date_of_birth, c.service_start_date) as member_age_at_service,

        c.loaded_at

    from claims c
    left join members m on c.member_id = m.member_id

)

select * from joined
