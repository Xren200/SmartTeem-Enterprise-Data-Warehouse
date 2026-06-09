-- dbt/models/2_wrk/wrk_staff.sql
-- Build the intermediate WRK staff table from STG.PUBLIC.PERSONNEL and WRK.PUBLIC.WRK_PARTY.

with source_personnel as (
    select
        ID_PERSONNEL,
        FONCTION_PERSONNEL,
        TS_DEBUT_ACTIVITE,
        TS_FIN_ACTIVITE,
        RAISON_FIN_ACTIVITE
    from {{ source('stg', 'personnel') }}
),
staff_party as (
    select
        PART_ID,
        SRC_ID,
        SRC_TYP
    from {{ ref('wrk_party') }}
)

select
    sp.PART_ID,
    p.ID_PERSONNEL as SRC_ID,
    p.FONCTION_PERSONNEL as SRC_TYP,
    p.TS_DEBUT_ACTIVITE as WORK_STRT_DTTM,
    p.TS_FIN_ACTIVITE as WORK_END_DTTM,
    p.RAISON_FIN_ACTIVITE as WORK_END_RESN,
    current_timestamp() as WRK_INSERTED_AT
from source_personnel p
left join staff_party sp
    on sp.SRC_ID = p.ID_PERSONNEL
    and sp.SRC_TYP = p.FONCTION_PERSONNEL
