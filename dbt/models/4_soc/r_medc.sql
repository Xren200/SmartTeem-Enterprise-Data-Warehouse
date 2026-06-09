-- models/4_soc/r_medc.sql
-- Load SOC.PUBLIC.R_MEDC from WRK.PUBLIC.WRK_MEDICINE.
-- The main transformation and MEDC_ID generation are handled in WRK.
-- This is a technical key table: once inserted, data should never be modified.
-- Use incremental append strategy to ensure immutability.

{{ config(
    materialized='incremental',
    unique_key=['MEDC_CD', 'MEDC_CATG', 'MANF_BRND'],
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
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_medicine
{% if is_incremental() %}
where not exists (
    select 1 from {{ this }} t 
    where t.MEDC_CD = wrk_medicine.MEDC_CD 
    and t.MEDC_CATG = wrk_medicine.MEDC_CATG
    and t.MANF_BRND = wrk_medicine.MANF_BRND
)
{% endif %}
