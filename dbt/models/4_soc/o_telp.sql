-- dbt/models/4_soc/o_telp.sql
-- Load SOC.PUBLIC.O_TELP from WRK.PUBLIC.WRK_TELEPHONE.

{{ config(
    materialized='incremental',
    unique_key=['PART_ID', 'CNTR_IND', 'TELP_NUM', 'STRT_VALD_DTTM'],
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_telephone as (
    select
        PART_ID,
        CNTR_IND,
        TELP_NUM,
        STRT_VALD_DTTM,
        END_VALD_DTTM
    from {{ ref('wrk_telephone') }}
)

select
    PART_ID,
    CNTR_IND,
    TELP_NUM,
    STRT_VALD_DTTM,
    END_VALD_DTTM,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_telephone
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t
    where t.PART_ID = wrk_telephone.PART_ID
      and t.CNTR_IND = wrk_telephone.CNTR_IND
      and t.TELP_NUM = wrk_telephone.TELP_NUM
      and t.STRT_VALD_DTTM = wrk_telephone.STRT_VALD_DTTM
)
{% endif %}
