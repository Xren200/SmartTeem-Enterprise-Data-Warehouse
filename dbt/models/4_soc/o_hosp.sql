-- dbt/models/4_soc/o_hosp.sql
-- Load SOC.PUBLIC.O_HOSP from WRK.PUBLIC.WRK_HOSPITALIZATION.

{{ config(
    materialized='incremental',
    unique_key='HOSP_ID',
    incremental_strategy='merge',
    post_hook=["{{ check_duplicates('HOSP_ID') }}"]
) }}

with wrk_hospitalization as (
    select
        HOSP_ID,
        ID_CONSULT,
        NO_CHAMBRE,
        HOSP_STRT_DTTM,
        HOSP_END_DTTM,
        HOSP_FINL_RATE,
        STFF_ID
    from {{ ref('wrk_hospitalization') }}
)

select
    HOSP_ID,
    ID_CONSULT as CONS_ID,
    NO_CHAMBRE as ROOM_NUM,
    HOSP_STRT_DTTM,
    HOSP_END_DTTM,
    HOSP_FINL_RATE,
    STFF_ID,
    {{ current_treatment_id() }} as EXEC_ID
from wrk_hospitalization
