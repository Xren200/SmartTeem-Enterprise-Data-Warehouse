-- dbt/models/2_wrk/wrk_telephone.sql
-- Build the intermediate WRK telephone table from STG.PUBLIC.PATIENT and SOC.PUBLIC.R_PART.

with source_patient as (
    select distinct
        ID_PATIENT,
        IND_PAYS_NUM_TELP,
        NUM_TELEPHONE,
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
    p.IND_PAYS_NUM_TELP as CNTR_IND,
    p.NUM_TELEPHONE as TELP_NUM,
    p.TS_CREATION_PATIENT as STRT_VALD_DTTM,
    p.TS_MAJ_PATIENT as END_VALD_DTTM,
    current_timestamp() as WRK_INSERTED_AT
from source_patient p
left join patient_party pp
    on pp.SRC_ID = p.ID_PATIENT
