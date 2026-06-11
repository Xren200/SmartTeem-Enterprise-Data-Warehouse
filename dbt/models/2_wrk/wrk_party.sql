-- models/2_wrk/wrk_party.sql
-- Build the PARTY entity from STG.PUBLIC.PERSONNEL and STG.PUBLIC.PATIENT.
-- The persistent PART_ID is assigned in SOC.PUBLIC.R_PART.

with source_personnel as (

    select
        ID_PERSONNEL,
        FONCTION_PERSONNEL
    from {{ source('stg', 'personnel') }}

),

source_patient as (

    select
        ID_PATIENT
    from {{ source('stg', 'patient') }}

),

unified_party as (

    select distinct
        ID_PERSONNEL as SRC_ID,
        FONCTION_PERSONNEL as SRC_TYP
    from source_personnel

    union

    select distinct
        ID_PATIENT as SRC_ID,
        'Patient' as SRC_TYP
    from source_patient

)

select
    SRC_ID,
    SRC_TYP,
    current_timestamp() as WRK_INSERTED_AT

from unified_party
