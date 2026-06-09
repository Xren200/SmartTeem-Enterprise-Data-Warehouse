-- ============================================================
-- Base REJ : creation de la table des rejets (Option A)
-- This database/schema stores data rows rejected during ETL/ELT.
-- ============================================================

CREATE SCHEMA IF NOT EXISTS REJ.PUBLIC;

CREATE TABLE IF NOT EXISTS REJ.PUBLIC.T_REJET (
    REJ_ID CHAR(36) NOT NULL DEFAULT UUID_STRING(),     -- Unique rejection row ID (surrogate key)
    RUN_ID CHAR(36),                                    -- Links to the pipeline execution run ID in T_SUIVI_RUN
    MODEL_NAME VARCHAR(100),                            -- Name of the table/model where the error occurred
    REJECT_REASON VARCHAR(500),                         -- Explanation of the rejection (e.g., Duplicates, Missing PK, Type cast fail)
    REJECT_TYPE VARCHAR(50),                            -- Class of error (e.g., DUPLICATE, NULL_VALUE, CONSTRAINT_VIOLATION)
    REJECTED_RECORD_JSON VARIANT,                       -- The complete row as a JSON object (semi-structured format)
    REJECTED_AT TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP, -- Timestamp of rejection
    CONSTRAINT PK_T_REJET PRIMARY KEY (REJ_ID)
);
