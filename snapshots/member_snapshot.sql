{% snapshot member_snapshot %}

{{
    config(
        target_database = 'HEALTHCARE_PROD',
        target_schema   = 'snapshots',
        unique_key      = 'member_id',
        strategy        = 'timestamp',
        updated_at      = 'source_updated_at'
    )
}}

select
    member_id,
    subscriber_id,
    first_name,
    last_name,
    full_name,
    date_of_birth,
    gender,
    race_ethnicity,
    preferred_language,
    email,
    phone_number,
    address_line_1,
    address_line_2,
    city,
    state,
    zip_code,
    enrollment_date,
    disenrollment_date,
    member_status,
    source_updated_at

from {{ ref('stg_members') }}

{% endsnapshot %}
