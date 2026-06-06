-- Optional: Summary view of recent runs
-- This view provides a quick overview of the most recent pipeline executions
-- and their aggregate statistics

select
    RUN_ID,
    RUN_NAME,
    RUN_TYPE,
    ENVIRONMENT,
    STARTED_AT,
    ENDED_AT,
    STATUS,
    TOTAL_MODELS,
    TOTAL_ROWS_PROCESSED,
    TOTAL_ROWS_ADDED,
    TOTAL_DUPLICATE_COUNT,
    datediff(second, STARTED_AT, coalesce(ENDED_AT, current_timestamp())) as duration_seconds,
    MESSAGE
from {{ source('tch', 'T_SUIVI_RUN') }}
order by STARTED_AT desc
