-- models/4_soc/r_part.sql
-- Load SOC.PUBLIC.R_PART from WRK.PUBLIC.WRK_PARTY.
-- PARTY is built in WRK by unifying PERSONNEL and PATIENT.
-- PART_ID is allocated once from a persistent Snowflake sequence.

{{ config(
    materialized='incremental',
    unique_key=['SRC_ID', 'SRC_TYP'],
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_party as (

    select
        SRC_ID,
        SRC_TYP
    from {{ ref('wrk_party') }}

),
new_parties as (

    select
        wrk_party.SRC_ID,
        wrk_party.SRC_TYP
    from wrk_party
    {% if is_incremental() %}
    where not exists (
        select 1
        from {{ this }} existing
        where existing.SRC_ID = wrk_party.SRC_ID
          and existing.SRC_TYP = wrk_party.SRC_TYP
    )
    {% endif %}

)

select
    SOC.PUBLIC.SEQ_PART_ID.nextval as PART_ID,
    SRC_ID,
    SRC_TYP,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from new_parties
