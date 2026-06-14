-- dbt/models/2_wrk/wrk_treatment.sql
-- Build the intermediate WRK treatment table from STG.PUBLIC.TRAITEMENT.

with source_treatment as (
    select distinct
        ID_TRAITEMENT,
        CD_MEDICAMENT,
        CATG_MEDICAMENT,
        MARQUE_FABRI,
        QTE_MEDICAMENT,
        DSC_POSOLOGIE,
        ID_CONSULT,
        TS_CREATION_TRAITEMENT
    from {{ source('stg', 'traitement') }}
)

select
    ID_TRAITEMENT as TRET_ID,
    CD_MEDICAMENT,
    CATG_MEDICAMENT,
    MARQUE_FABRI,
    QTE_MEDICAMENT as MEDC_QTY,
    DSC_POSOLOGIE as DOSG_DSC,
    ID_CONSULT as CONS_ID,
    TS_CREATION_TRAITEMENT as TRET_CRTN_DTTM,
    current_timestamp() as WRK_INSERTED_AT
from source_treatment
