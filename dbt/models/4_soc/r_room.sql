-- models/4_soc/r_room.sql
-- Load SOC.PUBLIC.R_ROOM from WRK.PUBLIC.WRK_ROOM.
-- SOC layer should not recreate the full table at each run, so we use incremental materialization.

{{ config(
    materialized='incremental',
    unique_key='ROOM_NUM',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_room as (

    select
        ROOM_NUM,
        ROOM_NAME,
        FLOR_NUM,
        BULD_NAME,
        ROOM_TYP,
        ROOM_DAY_RATE,
        CRTN_DT
    from {{ ref('wrk_room') }}

)

select
    ROOM_NUM,
    ROOM_NAME,
    FLOR_NUM,
    BULD_NAME,
    ROOM_TYP,
    ROOM_DAY_RATE,
    CRTN_DT,
    UUID_STRING() as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_room