-- models/4_soc/r_part.sql
-- Load SOC.PUBLIC.R_PART from WRK.PUBLIC.WRK_PARTY.
-- PARTY is built in WRK by unifying PERSONNEL and PATIENT.

{{ config(
    materialized='incremental',
    unique_key='PART_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_party as (

    select
        PART_ID,
        SRC_ID,
        SRC_TYP
    from {{ ref('wrk_party') }}

)

select
    PART_ID,
    SRC_ID,
    SRC_TYP,
    UUID_STRING() as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_party