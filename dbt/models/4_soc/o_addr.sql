-- dbt/models/4_soc/o_addr.sql
-- Load SOC.PUBLIC.O_ADDR from WRK.PUBLIC.WRK_ADDRESS.

{{ config(
    materialized='incremental',
    unique_key=['PART_ID', 'STRT_VALD_DTTM'],
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_address as (
    select
        PART_ID,
        STRT_NUM,
        STRT_DSC,
        COMP_STRT,
        POST_CD,
        CITY_NAME,
        CNTR_NAME,
        STRT_VALD_DTTM,
        END_VALD_DTTM
    from {{ ref('wrk_address') }}
)

select
    PART_ID,
    STRT_NUM,
    STRT_DSC,
    COMP_STRT,
    POST_CD,
    CITY_NAME,
    CNTR_NAME,
    STRT_VALD_DTTM,
    END_VALD_DTTM,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_address
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t
    where t.PART_ID = wrk_address.PART_ID
      and t.STRT_VALD_DTTM = wrk_address.STRT_VALD_DTTM
)
{% endif %}
