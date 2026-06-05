-- Transform STG.PUBLIC.CHAMBRE into SOC.PUBLIC.R_ROOM.

{{
  config(
    post_hook=["{{ check_duplicates('ROOM_NUM') }}"]
  )
}}

with source_chambre as (
    select
        NO_CHAMBRE,
        NOM_CHAMBRE,
        NO_ETAGE,
        NOM_BATIMENT,
        TYPE_CHAMBRE,
        PRIX_JOUR,
        DT_CREATION
    from {{ source('stg', 'chambre') }}
)
select
    NO_CHAMBRE as ROOM_NUM,
    NOM_CHAMBRE as ROOM_NAME,
    NO_ETAGE as FLOR_NUM,
    NOM_BATIMENT as BULD_NAME,
    TYPE_CHAMBRE as ROOM_TYP,
    PRIX_JOUR as ROOM_DAY_RATE,
    DT_CREATION as CRTN_DT,
    '{{ invocation_id }}' as EXEC_ID,
    current_timestamp() as INSERTED_AT
from source_chambre
