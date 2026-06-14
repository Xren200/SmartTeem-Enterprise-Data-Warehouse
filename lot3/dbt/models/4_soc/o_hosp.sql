-- dbt/models/4_soc/o_hosp.sql
-- Load SOC.PUBLIC.O_HOSP from WRK.PUBLIC.WRK_HOSPITALIZATION.

{{ config(
    materialized='incremental',
    unique_key='HOSP_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT'],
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
),
staff_party as (
    select
        PART_ID,
        SRC_ID
    from {{ ref('r_part') }}
    where SRC_TYP <> 'Patient'
)

select
    hospitalization.HOSP_ID,
    hospitalization.ID_CONSULT as CONS_ID,
    hospitalization.NO_CHAMBRE as ROOM_NUM,
    hospitalization.HOSP_STRT_DTTM,
    hospitalization.HOSP_END_DTTM,
    hospitalization.HOSP_FINL_RATE,
    staff.PART_ID as STFF_ID,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_hospitalization as hospitalization
left join staff_party as staff
    on staff.SRC_ID = hospitalization.STFF_ID
