{% macro log_execution_start() %}
  {#
    Pre-hook: runs before each table-materialized model.
    1. Detects whether the target relation already exists (first run = table absent).
       If absent, ROW_COUNT_BEFORE = 0 and no COUNT(*) is attempted (prevents crash).
    2. Captures ROW_COUNT_BEFORE from the current (old) version of the table.
    3. Inserts a STARTED row into TCH.PUBLIC.EXECUTION_LOG keyed by
       (invocation_id, model name). The post-hook macros will UPDATE this row.
    4. Prints a [START] line to the dbt terminal for immediate visibility.
  #}
  {% set row_count_before = 0 %}
  {% set mat_type = (config.get('meta') or {}).get('operation_perimeter', 'full') %}

  {% if execute %}
    {% set existing = adapter.get_relation(
        database=this.database,
        schema=this.schema,
        identifier=this.name
    ) %}
    {% if existing is not none %}
      {% set result = run_query("SELECT COUNT(*) FROM " ~ this) %}
      {% set row_count_before = result.columns[0].values()[0] %}
    {% endif %}
  {% endif %}

  {% if execute %}
    {% do log("[START] " ~ this.name ~ " | type=" ~ mat_type ~ " | rows_before=" ~ row_count_before, info=True) %}
  {% endif %}

  INSERT INTO TCH.PUBLIC.EXECUTION_LOG
      (EXEC_ID, MODEL_NAME, STARTED_AT, STATUS, MATERIALIZATION_TYPE, ROW_COUNT_BEFORE)
  VALUES (
      '{{ invocation_id }}',
      '{{ this.name }}',
      current_timestamp(),
      'STARTED',
      '{{ mat_type }}',
      {{ row_count_before }}
  )
{% endmacro %}
