-- TCH technical tracking: Transformation-level execution tracking
-- This model provides access to the T_SUIVI_TRMT table created by SQL
-- The table is populated by log_execution_start and log_execution_end macros
-- for each model execution in the dbt run

select
    TRMT_ID,
    RUN_ID,
    MODEL_NAME,
    TARGET_TABLE,
    MATERIALIZATION_TYPE,
    STARTED_AT,
    ENDED_AT,
    STATUS,
    ROW_COUNT_BEFORE,
    ROW_COUNT_AFTER,
    ROWS_ADDED,
    DUPLICATE_COUNT,
    MESSAGE,
    CREATED_AT
from {{ source('tch', 'T_SUIVI_TRMT') }}
