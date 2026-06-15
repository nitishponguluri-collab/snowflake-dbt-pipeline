with source as (

    select * from {{ source('healthcare_raw', 'claims') }}

),

renamed as (

    select
        -- identifiers
        cast(claim_id          as varchar(50))   as claim_id,
        cast(member_id         as varchar(50))   as member_id,
        cast(provider_id       as varchar(50))   as provider_id,
        cast(plan_id           as varchar(50))   as plan_id,

        -- dates
        cast(claim_date        as date)          as claim_date,
        cast(service_start_dt  as date)          as service_start_date,
        cast(service_end_dt    as date)          as service_end_date,
        cast(paid_date         as date)          as paid_date,

        -- financials (stored as integer cents; converted in marts layer)
        cast(claim_amount_cents  as integer)     as claim_amount_cents,
        cast(paid_amount_cents   as integer)     as paid_amount_cents,
        cast(denied_amount_cents as integer)     as denied_amount_cents,

        -- claim attributes
        upper(trim(claim_status))                as claim_status,
        upper(trim(claim_type))                  as claim_type,
        trim(diagnosis_code_primary)             as diagnosis_code_primary,
        trim(procedure_code)                     as procedure_code,
        cast(units_of_service as integer)        as units_of_service,

        -- metadata
        cast(created_at as timestamp_ntz)        as source_created_at,
        current_timestamp()                      as loaded_at

    from source
    where claim_id is not null

)

select * from renamed
