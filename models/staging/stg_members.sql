with source as (

    select * from {{ source('healthcare_raw', 'members') }}

),

renamed as (

    select
        -- surrogate key
        {{ dbt_utils.generate_surrogate_key(['member_id']) }} as member_key,

        -- identifiers
        cast(member_id          as varchar(50))  as member_id,
        cast(subscriber_id      as varchar(50))  as subscriber_id,

        -- demographics
        trim(first_name)                         as first_name,
        trim(last_name)                          as last_name,
        trim(first_name) || ' ' || trim(last_name) as full_name,
        cast(date_of_birth      as date)         as date_of_birth,
        upper(trim(gender))                      as gender,
        upper(trim(race_ethnicity))              as race_ethnicity,
        upper(trim(preferred_language))          as preferred_language,

        -- contact
        trim(lower(email))                       as email,
        trim(phone_number)                       as phone_number,

        -- address
        trim(address_line_1)                     as address_line_1,
        trim(address_line_2)                     as address_line_2,
        trim(city)                               as city,
        upper(trim(state))                       as state,
        trim(zip_code)                           as zip_code,

        -- enrollment
        cast(enrollment_date    as date)         as enrollment_date,
        cast(disenrollment_date as date)         as disenrollment_date,
        upper(trim(member_status))               as member_status,

        -- metadata
        cast(updated_at         as timestamp_ntz) as source_updated_at,
        current_timestamp()                       as loaded_at

    from source
    where member_id is not null

)

select * from renamed
