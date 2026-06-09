-- dbt/models/4_soc/o_stff.sql
-- Load SOC.PUBLIC.O_STFF from WRK.PUBLIC.WRK_STAFF.

{{ config(
    materialized='incremental',
    unique_key='PART_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT'],
    post_hook=["{{ check_duplicates('PART_ID') }}"]
) }}

with wrk_staff as (
    select
        PART_ID,
        WORK_STRT_DTTM,
        WORK_END_DTTM,
        WORK_END_RESN
    from {{ ref('wrk_staff') }}
)

select
    PART_ID,
    WORK_STRT_DTTM,
    WORK_END_DTTM,
    WORK_END_RESN,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_staff
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t where t.PART_ID = wrk_staff.PART_ID
)
{% endif %}
