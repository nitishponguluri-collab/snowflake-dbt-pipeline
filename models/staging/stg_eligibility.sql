with source as (

    select * from {{ source('healthcare_raw', 'eligibility') }}

),

renamed as (

    select
        -- identifiers
        cast(eligibility_id    as varchar(50))   as eligibility_id,
        cast(member_id         as varchar(50))   as member_id,
        cast(plan_id           as varchar(50))   as plan_id,
        cast(group_id          as varchar(50))   as group_id,
        cast(payer_id          as varchar(50))   as payer_id,

        -- coverage dates
        cast(effective_date    as date)          as effective_date,
        cast(termination_date  as date)          as termination_date,

        -- plan attributes
        upper(trim(plan_type))                   as plan_type,
        upper(trim(coverage_tier))               as coverage_tier,
        cast(premium_cents as integer)           as premium_cents,

        -- member relationship
        upper(trim(subscriber_relationship))     as subscriber_relationship,
        cast(is_subscriber as boolean)           as is_subscriber,

        -- metadata
        cast(created_at as timestamp_ntz)        as source_created_at,
        current_timestamp()                      as loaded_at

    from source
    where member_id is not null
      and effective_date is not null

)

select * from renamed
