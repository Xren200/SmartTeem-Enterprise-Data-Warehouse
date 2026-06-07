-- TCH technical tracking: Run-level execution tracking
-- This model provides access to the T_SUIVI_RUN table created by SQL
-- The table is populated by the init_run_start macro at dbt run start
-- and finalized by finalize_audit at dbt run end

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
    MESSAGE,
    CREATED_AT
from {{ source('tch', 'T_SUIVI_RUN') }}
