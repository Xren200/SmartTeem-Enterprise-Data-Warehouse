{% macro finalize_audit() %}
  {#
    on-run-end hook: fires once after all models in the run have finished.
    
    Part 1: Mark failed/skipped models in T_SUIVI_TRMT
    - Reads per-node status from dbt `results` context variable
    - Sets STATUS='FAILED' for any model that did not succeed
    - Captures actual error message from result.message
    
    Part 2: Finalize T_SUIVI_RUN
    - Calculate run-level aggregates (TOTAL_MODELS, TOTAL_ROWS_ADDED, etc.)
    - Set run STATUS to SUCCESS/FAILED based on results
    - Set ENDED_AT timestamp
    
    For error models: pre-hook wrote STATUS='STARTED'; post-hook never ran.
      → WHERE STATUS='STARTED' matches; UPDATE sets STATUS='FAILED' + MESSAGE.
    For skipped models: pre-hook never ran (dbt skips hooks for skipped nodes).
      → WHERE STATUS='STARTED' matches nothing; UPDATE is a safe no-op.
    For success models: post-hook already set STATUS='SUCCESS'.
      → WHERE STATUS='STARTED' matches nothing; no change.
  #}
  {% if execute %}
    {# Part 1: Mark failed/skipped transformations #}
    {% for result in results %}
      {% if result.status not in ['success', 'pass'] %}

        {% set raw_msg = result.message if result.message else 'dbt status: ' ~ result.status %}
        {% set safe_msg = raw_msg | replace("'", "''") | truncate(990) %}

        {% do run_query(
            "UPDATE TCH.PUBLIC.T_SUIVI_TRMT"
            ~ " SET STATUS   = 'FAILED',"
            ~ "     ENDED_AT = current_timestamp(),"
            ~ "     MESSAGE  = '" ~ safe_msg ~ "'"
            ~ " WHERE RUN_ID    = '" ~ invocation_id ~ "'"
            ~ " AND   MODEL_NAME = '" ~ result.node.name ~ "'"
            ~ " AND   STATUS     = 'STARTED'"
        ) %}

        {% do log("[AUDIT] " ~ result.node.name ~ " → FAILED (" ~ result.status ~ ")", info=True) %}

      {% endif %}
    {% endfor %}

    {# Part 2: Finalize run-level aggregates #}
    {% set run_status = 'SUCCESS' %}
    {% set has_failures = false %}
    
    {% for result in results %}
      {% if result.status not in ['success', 'pass'] %}
        {% set has_failures = true %}
        {% if run_status == 'SUCCESS' %}
          {% set run_status = 'FAILED' %}
        {% endif %}
      {% endif %}
    {% endfor %}

    {% set agg_result = run_query(
        "SELECT "
        ~ "COUNT(*) as total_models, "
        ~ "COALESCE(SUM(ROWS_ADDED), 0) as total_rows_added, "
        ~ "COALESCE(SUM(DUPLICATE_COUNT), 0) as total_duplicate_count "
        ~ "FROM TCH.PUBLIC.T_SUIVI_TRMT "
        ~ "WHERE RUN_ID = '" ~ invocation_id ~ "'"
    ) %}
    
    {% set total_models = agg_result.columns[0].values()[0] | int(0) %}
    {% set total_rows_added = agg_result.columns[1].values()[0] | int(0) %}
    {% set total_duplicate_count = agg_result.columns[2].values()[0] | int(0) %}

    {% do run_query(
        "UPDATE TCH.PUBLIC.T_SUIVI_RUN "
        ~ "SET ENDED_AT = current_timestamp(), "
        ~ "    STATUS = '" ~ run_status ~ "', "
        ~ "    TOTAL_MODELS = " ~ total_models ~ ", "
        ~ "    TOTAL_ROWS_ADDED = " ~ total_rows_added ~ ", "
        ~ "    TOTAL_DUPLICATE_COUNT = " ~ total_duplicate_count ~ " "
        ~ "WHERE RUN_ID = '" ~ invocation_id ~ "'"
    ) %}

    {% do log("[TCH] Run finalized: RUN_ID=" ~ invocation_id[:8] ~ " | STATUS=" ~ run_status ~ " | MODELS=" ~ total_models, info=True) %}
  {% endif %}
{% endmacro %}
