{% macro log_execution_end() %}
  {% set row_count_after = 0 %}
  {% set row_count_before = 0 %}
  {% set mat = config.get('materialized', 'table') %}

  {% if execute %}
    {% set after_result = run_query("SELECT COUNT(*) FROM " ~ this) %}
    {% set row_count_after = after_result.columns[0].values()[0] %}

    {% set before_result = run_query(
      "SELECT COALESCE(ROW_COUNT_BEFORE, 0)"
      ~ " FROM TCH.PUBLIC.T_SUIV_TRMT"
      ~ " WHERE EXEC_ID = " ~ current_treatment_id()
    ) %}
    {% set row_count_before = before_result.columns[0].values()[0] %}
  {% endif %}

  {% set rows_added = (
    row_count_after - row_count_before
    if mat == 'incremental'
    else row_count_after
  ) %}

  UPDATE TCH.PUBLIC.T_SUIV_TRMT
  SET
    EXEC_END_DTTM = current_timestamp(),
    EXEC_STTS_CD = 'OK',
    ROW_COUNT_AFTER = {{ row_count_after }},
    ROWS_ADDED = {{ rows_added }}
  WHERE EXEC_ID = {{ current_treatment_id() }}
    AND EXEC_STTS_CD = 'ENC'
{% endmacro %}
