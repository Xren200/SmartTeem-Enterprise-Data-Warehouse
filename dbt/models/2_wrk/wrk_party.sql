-- models/2_wrk/wrk_party.sql
-- Build the PARTY entity from STG.PUBLIC.PERSONNEL and STG.PUBLIC.PATIENT.
-- PART_ID is generated from the unique source identifier combination.
-- We do not use Snowflake IDENTITY here, as required by the mapping file.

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
    md5(coalesce(cast(SRC_TYP as varchar), '') || '-' || coalesce(cast(SRC_ID as varchar), '')) as PART_ID

    SRC_ID,
    SRC_TYP,

    current_timestamp() as WRK_INSERTED_AT

from unified_party