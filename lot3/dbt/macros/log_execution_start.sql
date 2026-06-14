{% macro log_execution_start() %}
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
    {% do log("[START] " ~ this.name ~ " | rows_before=" ~ row_count_before, info=True) %}
  {% endif %}

  INSERT INTO TCH.PUBLIC.T_SUIV_TRMT (
    RUN_ID,
    EXEC_ID,
    SCRPT_NAME,
    EXEC_STRT_DTTM,
    EXEC_STTS_CD,
    TARGET_TABLE,
    MATERIALIZATION_TYPE,
    ROW_COUNT_BEFORE
  )
  SELECT
    RUN_ID,
    TCH.PUBLIC.SEQ_EXEC_ID.nextval,
    '{{ this.name }}',
    current_timestamp(),
    'ENC',
    '{{ this.database }}.{{ this.schema }}.{{ this.name }}',
    '{{ mat }}',
    {{ row_count_before }}
  FROM TCH.PUBLIC.T_SUIV_RUN
  WHERE INVOCATION_ID = '{{ invocation_id }}'
{% endmacro %}
