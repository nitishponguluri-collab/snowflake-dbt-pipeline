{{
    config(
        materialized='table',
        cluster_by=['eligibility_month', 'member_id']
    )
}}

with eligibility as (

    select * from {{ ref('stg_eligibility') }}

),

dim_members as (

    select member_id, member_key
    from {{ ref('dim_members') }}

),

-- Explode each eligibility span into one row per calendar month
-- using a date spine so coverage_days is accurate per month
monthly as (

    select
        e.member_id,
        e.plan_id,
        e.group_id,
        e.payer_id,
        e.plan_type,
        e.coverage_tier,
        e.subscriber_relationship,
        e.is_subscriber,
        e.premium_cents,

        date_trunc('month', d.date_day)::date                     as eligibility_month,

        -- days covered within this calendar month
        datediff(
            'day',
            greatest(e.effective_date,   date_trunc('month', d.date_day)::date),
            least(
                coalesce(e.termination_date, current_date()),
                last_day(d.date_day)
            )
        ) + 1                                                      as coverage_days

    from eligibility e
    inner join {{ dbt_utils.date_spine(
        datepart   = 'day',
        start_date = "cast('" ~ var('start_date') ~ "' as date)",
        end_date   = 'current_date()'
    ) }} d
        on d.date_day >= e.effective_date
        and d.date_day <  coalesce(e.termination_date, current_date() + 1)
        -- one representative day per month is enough; pick the 1st
        and day(d.date_day) = 1

),

final as (

    select
        -- grain: one row per member per month per plan
        {{ dbt_utils.generate_surrogate_key(['m.member_id', 'mo.plan_id', 'mo.eligibility_month']) }}
            as eligibility_fact_key,

        dm.member_key,
        mo.member_id,
        mo.plan_id,
        mo.group_id,
        mo.payer_id,
        mo.eligibility_month,
        mo.plan_type,
        mo.coverage_tier,
        mo.subscriber_relationship,
        mo.is_subscriber,

        -- measures
        mo.coverage_days,
        {{ cents_to_dollars('mo.premium_cents') }}  as premium_amount,

        case
            when mo.coverage_days >= 28 then true
            else false
        end as is_full_month_covered

    from monthly mo
    inner join dim_members dm on mo.member_id = dm.member_id
    -- alias needed for surrogate key macro reference above
    left join dim_members m   on mo.member_id = m.member_id

)

select * from final
