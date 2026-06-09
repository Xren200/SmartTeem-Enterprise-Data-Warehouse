-- dbt/models/4_soc/o_cons.sql
-- Load SOC.PUBLIC.O_CONS from WRK.PUBLIC.WRK_CONSULTATION.

{{ config(
    materialized='incremental',
    unique_key='CONS_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT'],
    post_hook=["{{ check_duplicates('CONS_ID') }}"]
) }}

with wrk_consultation as (
    select
        CONS_ID,
        STFF_ID,
        PATN_ID,
        CONS_STRT_DTTM,
        CONS_END_DTTM,
        PATN_WEGH,
        PATN_TEMP,
        TEMP_UNIT,
        BLD_PRSS,
        PATH_DSC,
        DIBT_IND,
        TRET_ID,
        HOSP_IND
    from {{ ref('wrk_consultation') }}
)

select
    CONS_ID,
    STFF_ID,
    PATN_ID,
    CONS_STRT_DTTM,
    CONS_END_DTTM,
    PATN_WEGH,
    PATN_TEMP,
    TEMP_UNIT,
    BLD_PRSS,
    PATH_DSC,
    DIBT_IND,
    TRET_ID,
    HOSP_IND,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_consultation
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t where t.CONS_ID = wrk_consultation.CONS_ID
)
{% endif %}
