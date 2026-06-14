select
    SRC_ID,
    SRC_TYP
from {{ ref('r_part') }}
group by
    SRC_ID,
    SRC_TYP
having count(*) > 1
