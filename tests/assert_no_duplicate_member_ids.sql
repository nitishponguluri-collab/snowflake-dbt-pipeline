-- Singular test: fails if dim_members contains more than one row per member_id.
-- Duplicate member_ids break FK relationships in fact tables.
select
    member_id,
    count(*) as row_count
from {{ ref('dim_members') }}
group by member_id
having count(*) > 1
