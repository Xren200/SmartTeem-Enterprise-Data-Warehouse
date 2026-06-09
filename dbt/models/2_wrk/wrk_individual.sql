-- dbt/models/2_wrk/wrk_individual.sql
-- Build the intermediate WRK individual table from STG.PUBLIC.PATIENT and WRK.PUBLIC.WRK_PARTY.

with source_patient as (
    select
        ID_PATIENT,
        NOM_PATIENT,
        PRENOM_PATIENT,
        DT_NAISS,
        VILLE_NAISS,
        PAYS_NAISS,
        NUM_SECU,
        TS_CREATION_PATIENT,
        TS_MAJ_PATIENT
    from {{ source('stg', 'patient') }}
    qualify row_number() over (
        partition by ID_PATIENT
        order by TS_MAJ_PATIENT desc, TS_CREATION_PATIENT desc
    ) = 1
),
patient_party as (
    select
        PART_ID,
        SRC_ID
    from {{ ref('wrk_party') }}
    where SRC_TYP = 'Patient'
)

select
    pp.PART_ID,
    p.ID_PATIENT as SRC_ID,
    p.NOM_PATIENT as INDV_NAME,
    p.PRENOM_PATIENT as INDV_FIRS_NAME,
    null as INDV_STTS_CD,
    p.TS_CREATION_PATIENT as CRTN_DTTM,
    p.TS_MAJ_PATIENT as UPDT_DTTM,
    p.DT_NAISS as BIRT_DT,
    p.VILLE_NAISS as BIRT_CITY,
    p.PAYS_NAISS as BIRT_CNTR,
    p.NUM_SECU as SOCL_NUM,
    current_timestamp() as WRK_INSERTED_AT
from source_patient p
left join patient_party pp
    on pp.SRC_ID = p.ID_PATIENT
