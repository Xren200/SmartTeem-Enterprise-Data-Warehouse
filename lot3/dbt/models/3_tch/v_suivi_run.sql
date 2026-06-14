select
    RUN_ID,
    RUN_STRT_DTTM,
    RUN_END_DTTM,
    RUN_STTS_CD,
    INVOCATION_ID,
    MESSAGE
from {{ source('tch', 'T_SUIV_RUN') }}
