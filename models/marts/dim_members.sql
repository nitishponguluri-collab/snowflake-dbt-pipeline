{{
    config(materialized='table')
}}

with member_snapshot as (

    -- Pull the latest version of each member from the SCD2 snapshot.
    -- dbt_scd_id is the snapshot surrogate; we filter to current records.
    select * from {{ ref('member_snapshot') }}
    where dbt_valid_to is null

),

eligibility_summary as (

    select * from {{ ref('int_eligibility_summary') }}
    where is_currently_active = true

),

members as (

    select * from {{ ref('stg_members') }}

),

final as (

    select
        -- keys
        m.member_key,
        m.member_id,
        m.subscriber_id,

        -- demographics
        m.first_name,
        m.last_name,
        m.full_name,
        m.date_of_birth,
        datediff('year', m.date_of_birth, current_date()) as current_age,
        m.gender,
        m.race_ethnicity,
        m.preferred_language,

        -- contact
        m.email,
        m.phone_number,

        -- address
        m.address_line_1,
        m.address_line_2,
        m.city,
        m.state,
        m.zip_code,

        -- enrollment
        m.enrollment_date,
        m.disenrollment_date,
        m.member_status,
        case
            when m.member_status = 'ACTIVE' then true
            else false
        end as is_active,

        -- current plan (from eligibility)
        e.plan_id               as current_plan_id,
        e.plan_type             as current_plan_type,
        e.coverage_tier         as current_coverage_tier,
        e.payer_id              as current_payer_id,
        e.total_coverage_days,

        -- SCD2 tracking columns from snapshot
        s.dbt_scd_id,
        s.dbt_updated_at        as record_updated_at,
        s.dbt_valid_from        as valid_from,
        s.dbt_valid_to          as valid_to,

        m.source_updated_at,
        m.loaded_at

    from members m
    left join member_snapshot s  on m.member_id = s.member_id
    left join eligibility_summary e on m.member_id = e.member_id

)

select * from final
