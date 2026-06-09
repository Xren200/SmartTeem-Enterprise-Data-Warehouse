-- dbt/models/4_soc/o_indv.sql
-- Load SOC.PUBLIC.O_INDV from WRK.PUBLIC.WRK_INDIVIDUAL.

{{ config(
    materialized='incremental',
    unique_key='PART_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT'],
    post_hook=["{{ check_duplicates('PART_ID') }}"]
) }}

with wrk_individual as (
    select
        PART_ID,
        INDV_NAME,
        INDV_FIRS_NAME,
        INDV_STTS_CD,
        CRTN_DTTM,
        UPDT_DTTM,
        BIRT_DT,
        BIRT_CITY,
        BIRT_CNTR,
        SOCL_NUM
    from {{ ref('wrk_individual') }}
)

select
    PART_ID,
    INDV_NAME,
    INDV_FIRS_NAME,
    INDV_STTS_CD,
    CRTN_DTTM,
    UPDT_DTTM,
    BIRT_DT,
    BIRT_CITY,
    BIRT_CNTR,
    SOCL_NUM,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_individual
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t where t.PART_ID = wrk_individual.PART_ID
)
{% endif %}
