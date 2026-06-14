select
    RUN_ID,
    RUN_STRT_DTTM,
    RUN_END_DTTM,
    RUN_STTS_CD,
    datediff(
      second,
      RUN_STRT_DTTM,
      coalesce(RUN_END_DTTM, current_timestamp())
    ) as DURATION_SECONDS,
    MESSAGE
from {{ source('tch', 'T_SUIV_RUN') }}
order by RUN_STRT_DTTM desc
