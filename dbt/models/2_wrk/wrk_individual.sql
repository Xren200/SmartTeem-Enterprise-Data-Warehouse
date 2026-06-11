-- dbt/models/2_wrk/wrk_individual.sql
-- Build the intermediate WRK individual table from STG personnel and patient data.

with source_personnel as (
    select
        ID_PERSONNEL,
        NOM_PERSONNEL,
        PRENOM_PERSONNEL,
        FONCTION_PERSONNEL,
        CD_STATUT_PERSONNEL,
        TS_CREATION_PERSONNEL,
        TS_MAJ_PERSONNEL
    from {{ source('stg', 'personnel') }}
    qualify row_number() over (
        partition by ID_PERSONNEL, FONCTION_PERSONNEL
        order by TS_MAJ_PERSONNEL desc, TS_CREATION_PERSONNEL desc
    ) = 1
),
source_patient as (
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
party as (
    select
        PART_ID,
        SRC_ID,
        SRC_TYP
    from {{ ref('r_part') }}
),
individuals as (
    select
        p.ID_PERSONNEL as SRC_ID,
        p.FONCTION_PERSONNEL as SRC_TYP,
        p.NOM_PERSONNEL as INDV_NAME,
        p.PRENOM_PERSONNEL as INDV_FIRS_NAME,
        p.CD_STATUT_PERSONNEL as INDV_STTS_CD,
        p.TS_CREATION_PERSONNEL as CRTN_DTTM,
        p.TS_MAJ_PERSONNEL as UPDT_DTTM,
        cast(null as date) as BIRT_DT,
        cast(null as varchar(100)) as BIRT_CITY,
        cast(null as varchar(100)) as BIRT_CNTR,
        cast(null as varchar(15)) as SOCL_NUM
    from source_personnel p

    union all

    select
        p.ID_PATIENT as SRC_ID,
        'Patient' as SRC_TYP,
        p.NOM_PATIENT as INDV_NAME,
        p.PRENOM_PATIENT as INDV_FIRS_NAME,
        'Actif' as INDV_STTS_CD,
        p.TS_CREATION_PATIENT as CRTN_DTTM,
        p.TS_MAJ_PATIENT as UPDT_DTTM,
        p.DT_NAISS as BIRT_DT,
        p.VILLE_NAISS as BIRT_CITY,
        p.PAYS_NAISS as BIRT_CNTR,
        p.NUM_SECU as SOCL_NUM
    from source_patient p
)

select
    party.PART_ID,
    individuals.SRC_ID,
    individuals.INDV_NAME,
    individuals.INDV_FIRS_NAME,
    individuals.INDV_STTS_CD,
    individuals.CRTN_DTTM,
    individuals.UPDT_DTTM,
    individuals.BIRT_DT,
    individuals.BIRT_CITY,
    individuals.BIRT_CNTR,
    individuals.SOCL_NUM,
    current_timestamp() as WRK_INSERTED_AT
from individuals
left join party
    on party.SRC_ID = individuals.SRC_ID
   and party.SRC_TYP = individuals.SRC_TYP
