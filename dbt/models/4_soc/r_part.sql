-- models/4_soc/r_part.sql
-- Load SOC.PUBLIC.R_PART from WRK.PUBLIC.WRK_PARTY.
-- PARTY is built in WRK by unifying PERSONNEL and PATIENT.
-- This is a technical key table: once inserted, data should never be modified.
-- Use incremental append strategy to ensure immutability.

{{ config(
    materialized='incremental',
    unique_key=['SRC_ID', 'SRC_TYP'],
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
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_party
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t 
    where t.SRC_ID = wrk_party.SRC_ID 
    and t.SRC_TYP = wrk_party.SRC_TYP
)
{% endif %}
