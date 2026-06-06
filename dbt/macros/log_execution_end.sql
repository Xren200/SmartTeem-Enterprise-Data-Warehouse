{% macro log_execution_end() %}
  {% set row_count_after  = 0 %}
  {% set row_count_before = 0 %}
  {% set mat = config.get('materialized', 'table') %}    

  {% if execute %}
    {% set after_result = run_query("SELECT COUNT(*) FROM " ~ this) %}
    {% set row_count_after = after_result.columns[0].values()[0] %}

    {% set before_result = run_query(
        "SELECT COALESCE(ROW_COUNT_BEFORE, 0)"
        ~ " FROM TCH.PUBLIC.T_SUIVI_TRMT"
        ~ " WHERE RUN_ID = '" ~ invocation_id ~ "'"
        ~ " AND MODEL_NAME = '" ~ this.name ~ "'"
        ~ " AND STATUS = 'STARTED'"
    ) %}
    {% set row_count_before = before_result.columns[0].values()[0] %}
  {% endif %}

  {% set rows_added = (row_count_after - row_count_before)
                      if mat == 'incremental'             
                      else row_count_after %}

  {% if execute %}
    {% do log("[END]   " ~ this.name ~ " | mat=" ~ mat ~ " | rows_after=" ~ row_count_after ~ " | rows_added=" ~ rows_added, info=True) %}
  {% endif %}

  UPDATE TCH.PUBLIC.T_SUIVI_TRMT
  SET
      ENDED_AT        = current_timestamp(),
      STATUS          = 'SUCCESS',
      ROW_COUNT_AFTER = {{ row_count_after }},
      ROWS_ADDED      = {{ rows_added }}
  WHERE RUN_ID    = '{{ invocation_id }}'
    AND MODEL_NAME = '{{ this.name }}'
    AND STATUS     = 'STARTED'
{% endmacro %}