{% macro log_execution_end() %}
  {#
    Post-hook: runs after the model materializes.
    1. Counts rows in the freshly-built table (ROW_COUNT_AFTER).
    2. Reads ROW_COUNT_BEFORE from the EXECUTION_LOG row the pre-hook wrote,
       so ROWS_ADDED can be computed in Jinja and printed to the terminal.
    3. Computes ROWS_ADDED:
         'full'  → ROWS_ADDED = ROW_COUNT_AFTER             (total rows in full rebuild)
         'delta' → ROWS_ADDED = ROW_COUNT_AFTER - ROW_COUNT_BEFORE  (net new rows)
    4. Prints an [END] line to the dbt terminal for immediate visibility.
    5. If the model itself failed, this post-hook never runs, so the row stays at
       STATUS='STARTED' — an implicit failure signal.
  #}
  {% set row_count_after  = 0 %}
  {% set row_count_before = 0 %}
  {% set mat_type = (config.get('meta') or {}).get('operation_perimeter', 'full') %}

  {% if execute %}
    {% set after_result = run_query("SELECT COUNT(*) FROM " ~ this) %}
    {% set row_count_after = after_result.columns[0].values()[0] %}

    {% set before_result = run_query(
        "SELECT COALESCE(ROW_COUNT_BEFORE, 0)"
        ~ " FROM TCH.PUBLIC.EXECUTION_LOG"
        ~ " WHERE EXEC_ID = '" ~ invocation_id ~ "'"
        ~ " AND MODEL_NAME = '" ~ this.name ~ "'"
    ) %}
    {% set row_count_before = before_result.columns[0].values()[0] %}
  {% endif %}

  {% set rows_added = row_count_after if mat_type != 'delta' else (row_count_after - row_count_before) %}

  {% if execute %}
    {% do log("[END]   " ~ this.name ~ " | type=" ~ mat_type ~ " | rows_after=" ~ row_count_after ~ " | rows_added=" ~ rows_added, info=True) %}
  {% endif %}

  UPDATE TCH.PUBLIC.EXECUTION_LOG
  SET
      ENDED_AT        = current_timestamp(),
      STATUS          = 'SUCCESS',
      ROW_COUNT_AFTER = {{ row_count_after }},
      ROWS_ADDED      = {{ rows_added }}
  WHERE EXEC_ID    = '{{ invocation_id }}'
    AND MODEL_NAME = '{{ this.name }}'
{% endmacro %}
