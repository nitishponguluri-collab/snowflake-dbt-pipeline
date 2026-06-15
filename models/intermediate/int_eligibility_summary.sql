with eligibility as (

    select * from {{ ref('stg_eligibility') }}

),

summary as (

    select
        member_id,
        plan_id,
        group_id,
        payer_id,
        plan_type,
        coverage_tier,
        subscriber_relationship,
        is_subscriber,

        -- earliest effective date per member-plan combination
        min(effective_date)                                           as first_effective_date,
        -- most recent termination date (null = currently active)
        max(termination_date)                                         as last_termination_date,

        -- coverage days: sum across all eligibility spans for this member-plan
        sum(
            datediff(
                'day',
                effective_date,
                coalesce(termination_date, current_date())
            )
        )                                                             as total_coverage_days,

        -- active flag: at least one open-ended span (no termination or future termination)
        max(
            case
                when termination_date is null or termination_date >= current_date()
                then 1
                else 0
            end
        )::boolean                                                    as is_currently_active,

        -- most recent premium (cents) for cost reporting
        max_by(premium_cents, effective_date)                         as current_premium_cents,

        count(*)                                                      as eligibility_span_count

    from eligibility
    group by
        member_id,
        plan_id,
        group_id,
        payer_id,
        plan_type,
        coverage_tier,
        subscriber_relationship,
        is_subscriber

)

select * from summary
