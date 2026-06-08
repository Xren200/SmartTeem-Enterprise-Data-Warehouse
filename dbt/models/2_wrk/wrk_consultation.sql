-- dbt/models/2_wrk/wrk_consultation.sql
-- Build the intermediate WRK consultation table from STG.PUBLIC.CONSULTATION.

with source_consultation as (
    select
        ID_CONSULT,
        ID_PERSONNEL,
        ID_PATIENT,
        TS_DEBUT_CONSULT,
        TS_FIN_CONSULT,
        POIDS_PATIENT,
        TEMP_PATIENT,
        UNIT_TEMP,
        TENSION_PATIENT,
        DSC_PATHO,
        INDIC_DIABETE,
        ID_TRAITEMENT,
        INDIC_HOSPI
    from {{ source('stg', 'consultation') }}
)

select
    ID_CONSULT as CONS_ID,
    ID_PERSONNEL as STFF_ID,
    ID_PATIENT as PATN_ID,
    TS_DEBUT_CONSULT as CONS_STRT_DTTM,
    TS_FIN_CONSULT as CONS_END_DTTM,
    POIDS_PATIENT as PATN_WEGH,
    TEMP_PATIENT as PATN_TEMP,
    UNIT_TEMP,
    TENSION_PATIENT as BLD_PRSS,
    DSC_PATHO as PATH_DSC,
    case when lower(INDIC_DIABETE) in ('1', 'true', 'yes') then 1 else 0 end as DIBT_IND,
    ID_TRAITEMENT as TRET_ID,
    case when lower(INDIC_HOSPI) in ('1', 'true', 'yes') then 1 else 0 end as HOSP_IND,
    current_timestamp() as WRK_INSERTED_AT
from source_consultation
