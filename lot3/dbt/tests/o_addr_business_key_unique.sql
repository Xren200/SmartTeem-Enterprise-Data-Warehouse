select
    PART_ID,
    STRT_VALD_DTTM
from {{ ref('o_addr') }}
group by
    PART_ID,
    STRT_VALD_DTTM
having count(*) > 1
