-- Transform STG.PUBLIC.CHAMBRE into SOC.PUBLIC.R_ROOM.

{{ config(
    materialized='incremental',
    unique_key='ROOM_NUM',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT'],
    post_hook=["{{ check_duplicates('ROOM_NUM') }}"]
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
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_room
