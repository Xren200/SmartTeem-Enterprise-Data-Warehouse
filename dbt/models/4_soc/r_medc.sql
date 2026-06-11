-- models/4_soc/r_medc.sql
-- Load SOC.PUBLIC.R_MEDC from WRK.PUBLIC.WRK_MEDICINE.
-- MEDC_ID is allocated once from a persistent Snowflake sequence.

{{ config(
    materialized='incremental',
    unique_key=['MEDC_CD', 'MEDC_CATG', 'MANF_BRND'],
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}

with wrk_medicine as (

    select
        MEDC_CD,
        MEDC_NAME,
        MEDC_COND,
        MEDC_CATG,
        MANF_BRND
    from {{ ref('wrk_medicine') }}

),
new_medicines as (

    select
        wrk_medicine.MEDC_CD,
        wrk_medicine.MEDC_NAME,
        wrk_medicine.MEDC_COND,
        wrk_medicine.MEDC_CATG,
        wrk_medicine.MANF_BRND
    from wrk_medicine
    {% if is_incremental() %}
    where not exists (
        select 1
        from {{ this }} existing
        where existing.MEDC_CD = wrk_medicine.MEDC_CD
          and existing.MEDC_CATG = wrk_medicine.MEDC_CATG
          and existing.MANF_BRND = wrk_medicine.MANF_BRND
    )
    {% endif %}

)

select
    SOC.PUBLIC.SEQ_MEDC_ID.nextval as MEDC_ID,
    MEDC_CD,
    MEDC_NAME,
    MEDC_COND,
    MEDC_CATG,
    MANF_BRND,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from new_medicines
