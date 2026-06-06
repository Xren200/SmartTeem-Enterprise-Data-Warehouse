{% macro init_run_start() %}
  {#
    on-run-start hook: fires once at the beginning of a dbt run.
    Creates a single T_SUIVI_RUN row to track the entire pipeline execution.
    The RUN_ID is derived from dbt's invocation_id.
    
    Fields populated at start:
    - RUN_ID: invocation_id (unique identifier for this run)
    - RUN_TYPE: dbt (hardcoded, can be overridden via variable)
    - STARTED_AT: current timestamp
    - STATUS: STARTED
    
    Fields to be updated at run-end:
    - ENDED_AT, STATUS, TOTAL_MODELS, TOTAL_ROWS_PROCESSED, TOTAL_ROWS_ADDED, etc.
  #}
  {% if execute %}
    {% set run_type = var('tch_run_type', 'dbt') %}
    {% set environment = var('tch_environment', 'DEV') %}
    {% set run_name = var('tch_run_name', 'dbt_run_' ~ invocation_id[:8]) %}
    
    {% do run_query(
        "INSERT INTO TCH.PUBLIC.T_SUIVI_RUN "
        ~ "(RUN_ID, RUN_NAME, RUN_TYPE, ENVIRONMENT, STARTED_AT, STATUS) "
        ~ "VALUES ("
        ~ "'" ~ invocation_id ~ "', "
        ~ "'" ~ run_name ~ "', "
        ~ "'" ~ run_type ~ "', "
        ~ "'" ~ environment ~ "', "
        ~ "current_timestamp(), "
        ~ "'STARTED'"
        ~ ")"
    ) %}
    
    {% do log("[TCH] Run initialized: RUN_ID=" ~ invocation_id[:8], info=True) %}
  {% endif %}
{% endmacro %}
