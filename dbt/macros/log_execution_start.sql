{% macro log_execution_start() %}
  {#
    Pre-hook: runs before every model carrying the audit hooks
    (WRK = table, SOC = incremental, derived TCH = table).
    1. Records the dbt materialization (view/table/incremental) with
       config.get('materialized') 
    2. Detects whether the target already exists (first dbt run = table absent for
       WRK, which dbt creates; install_sid pre-creates SOC, so it exists but is empty).
       If absent, ROW_COUNT_BEFORE = 0 and no COUNT(*) is attempted (prevents crash).
    3. Captures ROW_COUNT_BEFORE from the current (old) version of the table — kept
       for information only; ROWS_ADDED is derived in the post-hook.
    4. Inserts a STARTED row into TCH.PUBLIC.EXECUTION_LOG keyed by
       (invocation_id, model name). The post-hook UPDATEs this row.
    5. Prints a [START] line to the dbt terminal.
  #}
  {% set row_count_before = 0 %}
  {% set mat = config.get('materialized', 'table') %}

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
    {% do log("[START] " ~ this.name ~ " | mat=" ~ mat ~ " | rows_before=" ~ row_count_before, info=True) %}
  {% endif %}

  INSERT INTO TCH.PUBLIC.EXECUTION_LOG
      (EXEC_ID, MODEL_NAME, STARTED_AT, STATUS, MATERIALIZATION_TYPE, ROW_COUNT_BEFORE)
  VALUES (
      '{{ invocation_id }}',
      '{{ this.name }}',
      current_timestamp(),
      'STARTED',
      '{{ mat }}',
      {{ row_count_before }}
  )
{% endmacro %}