-- dbt/models/4_soc/o_tret.sql
-- Load SOC.PUBLIC.O_TRET from WRK.PUBLIC.WRK_TREATMENT and SOC.PUBLIC.R_MEDC.

{{ config(
    materialized='incremental',
    unique_key='TRET_ID',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT'],
    post_hook=["{{ check_duplicates('TRET_ID') }}"]
) }}

with wrk_treatment as (
    select
        TRET_ID,
        CD_MEDICAMENT,
        CATG_MEDICAMENT,
        MARQUE_FABRI,
        MEDC_QTY,
        DOSG_DSC,
        CONS_ID,
        TRET_CRTN_DTTM
    from {{ ref('wrk_treatment') }}
),
r_medc as (
    select
        MEDC_ID,
        MEDC_CD,
        MEDC_CATG,
        MANF_BRND
    from {{ ref('r_medc') }}
)

select
    t.TRET_ID,
    m.MEDC_ID,
    t.MEDC_QTY,
    t.DOSG_DSC,
    t.CONS_ID,
    t.TRET_CRTN_DTTM,
    {{ current_treatment_id() }} as EXEC_ID,
    current_timestamp() as INSERTED_AT
from wrk_treatment t
join r_medc m
    on m.MEDC_CD = t.CD_MEDICAMENT
   and m.MEDC_CATG = t.CATG_MEDICAMENT
   and m.MANF_BRND = t.MARQUE_FABRI
