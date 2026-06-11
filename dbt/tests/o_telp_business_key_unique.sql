select
    PART_ID,
    STRT_VALD_DTTM
from {{ ref('o_telp') }}
group by
    PART_ID,
    STRT_VALD_DTTM
having count(*) > 1
