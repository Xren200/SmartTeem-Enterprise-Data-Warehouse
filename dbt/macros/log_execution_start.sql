{% macro log_execution_start() %}
  {#
    Pre-hook: runs before every model carrying the audit hooks.
    1. Records the dbt materialization (view/table/incremental).
    2. Detects whether the target already exists.
       If absent, ROW_COUNT_BEFORE = 0 and no COUNT(*) is attempted (prevents crash).
    3. Captures ROW_COUNT_BEFORE from the current (old) version of the table.
    4. Inserts a STARTED row into TCH.PUBLIC.T_SUIVI_TRMT keyed by
       (TRMT_ID, RUN_ID, model name). The post-hook UPDATEs this row.
    5. Prints a [START] line to the dbt terminal.
  #}
  {% set row_count_before = 0 %}
  {% set mat = config.get('materialized', 'table') %}
  {% set trmt_id = modules.uuid.uuid4().hex | upper %}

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

  INSERT INTO TCH.PUBLIC.T_SUIVI_TRMT
      (TRMT_ID, RUN_ID, MODEL_NAME, TARGET_TABLE, MATERIALIZATION_TYPE, STARTED_AT, STATUS, ROW_COUNT_BEFORE)
  VALUES (
      '{{ trmt_id }}',
      '{{ invocation_id }}',
      '{{ this.name }}',
      '{{ this.database }}.{{ this.schema }}.{{ this.name }}',
      '{{ mat }}',
      current_timestamp(),
      'STARTED',
      {{ row_count_before }}
  )
{% endmacro %}