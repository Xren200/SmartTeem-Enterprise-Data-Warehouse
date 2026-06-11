with source_medicament as (

    select
        CD_MEDICAMENT,
        NOM_MEDICAMENT,
        CONDIT_MEDICAMENT,
        CATG_MEDICAMENT,
        MARQUE_FABRI
    from {{ source('stg', 'medicament') }}

),

deduplicated_medicament as (

    select
        CD_MEDICAMENT,
        CATG_MEDICAMENT,
        MARQUE_FABRI,
        max(NOM_MEDICAMENT) as NOM_MEDICAMENT,
        max(CONDIT_MEDICAMENT) as CONDIT_MEDICAMENT
    from source_medicament
    group by
        CD_MEDICAMENT,
        CATG_MEDICAMENT,
        MARQUE_FABRI

)

select
    md5(coalesce(cast(CD_MEDICAMENT as varchar), '') || '-' || coalesce(cast(CATG_MEDICAMENT as varchar), '') || '-' || coalesce(cast(MARQUE_FABRI as varchar), '')) as MEDC_ID,

    CD_MEDICAMENT as MEDC_CD,
    NOM_MEDICAMENT as MEDC_NAME,
    CONDIT_MEDICAMENT as MEDC_COND,
    CATG_MEDICAMENT as MEDC_CATG,
    MARQUE_FABRI as MANF_BRND,

    current_timestamp() as WRK_INSERTED_AT

from deduplicated_medicament