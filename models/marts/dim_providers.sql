{{
    config(materialized='table')
}}

with providers as (

    -- Providers are sourced directly from the raw layer via a staging-style CTE.
    -- A dedicated stg_providers model should be added if provider data grows complex.
    select
        cast(provider_id        as varchar(50))  as provider_id,
        trim(provider_name)                      as provider_name,
        trim(npi_number)                         as npi_number,
        upper(trim(specialty_code))              as specialty_code,
        upper(trim(provider_type_code))          as provider_type_code,

        -- address
        trim(address_line_1)                     as address_line_1,
        trim(city)                               as city,
        upper(trim(state))                       as state,
        trim(zip_code)                           as zip_code,

        cast(is_in_network as boolean)           as is_in_network,
        cast(is_accepting_patients as boolean)   as is_accepting_patients,
        cast(contract_start_date as date)        as contract_start_date,
        cast(contract_end_date   as date)        as contract_end_date,
        current_timestamp()                      as loaded_at

    from {{ source('healthcare_raw', 'providers') }}
    where provider_id is not null
      and npi_number  is not null

),

provider_types as (

    select * from {{ ref('provider_types') }}

),

final as (

    select
        p.provider_id,
        p.provider_name,
        p.npi_number,
        p.specialty_code,
        p.provider_type_code,
        pt.provider_type_name,
        pt.is_specialist,

        p.address_line_1,
        p.city,
        p.state,
        p.zip_code,

        p.is_in_network,
        p.is_accepting_patients,
        p.contract_start_date,
        p.contract_end_date,

        case
            when p.contract_end_date is null or p.contract_end_date >= current_date()
            then true
            else false
        end as is_active_contract,

        p.loaded_at

    from providers p
    left join provider_types pt on p.provider_type_code = pt.provider_type_code

)

select * from final
