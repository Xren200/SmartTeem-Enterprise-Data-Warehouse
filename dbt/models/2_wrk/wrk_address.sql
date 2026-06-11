-- dbt/models/2_wrk/wrk_address.sql
-- Build the intermediate WRK address table from STG.PUBLIC.PATIENT and SOC.PUBLIC.R_PART.

with source_patient as (
    select distinct
        ID_PATIENT,
        NUM_VOIE,
        DSC_VOIE,
        CMPL_VOIE,
        CD_POSTAL,
        VILLE,
        PAYS,
        TS_CREATION_PATIENT,
        TS_MAJ_PATIENT
    from {{ source('stg', 'patient') }}
),
patient_party as (
    select
        PART_ID,
        SRC_ID
    from {{ ref('r_part') }}
    where SRC_TYP = 'Patient'
)

select
    pp.PART_ID,
    p.NUM_VOIE as STRT_NUM,
    p.DSC_VOIE as STRT_DSC,
    p.CMPL_VOIE as COMP_STRT,
    p.CD_POSTAL as POST_CD,
    p.VILLE as CITY_NAME,
    p.PAYS as CNTR_NAME,
    p.TS_CREATION_PATIENT as STRT_VALD_DTTM,
    p.TS_MAJ_PATIENT as END_VALD_DTTM,
    current_timestamp() as WRK_INSERTED_AT
from source_patient p
left join patient_party pp
    on pp.SRC_ID = p.ID_PATIENT
