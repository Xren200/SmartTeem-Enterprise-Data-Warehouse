select
    MEDC_CD,
    MEDC_CATG,
    MANF_BRND
from {{ ref('r_medc') }}
group by
    MEDC_CD,
    MEDC_CATG,
    MANF_BRND
having count(*) > 1
