-- dbt/models/2_wrk/wrk_hospitalization.sql
-- Build the intermediate WRK hospitalization table from STG.PUBLIC.HOSPITALISATION.

with source_hospitalisation as (
    select distinct
        ID_HOSPI,
        ID_CONSULT,
        NO_CHAMBRE,
        TS_DEBUT_HOSPI,
        TS_FIN_HOSPI,
        COUT_HOSPI,
        ID_PERSONNEL_RESP
    from {{ source('stg', 'hospitalisation') }}
)

select
    ID_HOSPI as HOSP_ID,
    ID_CONSULT,
    NO_CHAMBRE,
    TS_DEBUT_HOSPI as HOSP_STRT_DTTM,
    TS_FIN_HOSPI as HOSP_END_DTTM,
    COUT_HOSPI as HOSP_FINL_RATE,
    ID_PERSONNEL_RESP as STFF_ID,
    current_timestamp() as WRK_INSERTED_AT
from source_hospitalisation
