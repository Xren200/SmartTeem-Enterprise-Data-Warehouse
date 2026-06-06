-- models/4_soc/r_medc.sql
-- Load SOC.PUBLIC.R_MEDC from WRK.PUBLIC.WRK_MEDICINE.
-- The main transformation and MEDC_ID generation are handled in WRK.

{{ config(
    materialized='incremental',
    unique_key='MEDC_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_medicine as (

    select
        MEDC_ID,
        MEDC_CD,
        MEDC_NAME,
        MEDC_COND,
        MEDC_CATG,
        MANF_BRND
    from {{ ref('wrk_medicine') }}

)

select
    MEDC_ID,
    MEDC_CD,
    MEDC_NAME,
    MEDC_COND,
    MEDC_CATG,
    MANF_BRND,
    UUID_STRING() as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_medicine