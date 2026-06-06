{% macro check_duplicates(key_column) %}
  {#
    Post-hook (runs second, after log_execution_end): optional per-model duplicate check.

    Usage in a model config block:
        {{ config(post_hook=["{{ check_duplicates('MY_KEY_COL') }}"]) }}

    Behavior:
    - Counts key_column groups with more than one row in the freshly-built table.
    - If duplicates found:
        * Emits a WARNING line to the dbt console (visible in `dbt run` output).
        * Overwrites STATUS='WARNING' and sets DUPLICATE_COUNT in EXECUTION_LOG,
          overriding the 'SUCCESS' written by log_execution_end.
    - If clean:
        * Emits an OK line to the console; EXECUTION_LOG is left at STATUS='SUCCESS'.

    Ordering note: this must run AFTER log_execution_end so that the WARNING
    correctly overrides SUCCESS rather than being overwritten by it.
  #}
  {% if execute %}
    {% set dup_query %}
      SELECT COUNT(*) FROM (
        SELECT {{ key_column }}
        FROM {{ this }}
        GROUP BY {{ key_column }}
        HAVING COUNT(*) > 1
      )
    {% endset %}

    {% set result    = run_query(dup_query) %}
    {% set dup_count = result.columns[0].values()[0] %}

    {% if dup_count > 0 %}
      {% do log(
        "[WARNING] " ~ dup_count ~ " duplicate(s) on " ~ key_column ~ " detected in " ~ this.name,
        info=True
      ) %}
      UPDATE TCH.PUBLIC.EXECUTION_LOG
      SET
          STATUS          = 'WARNING',
          DUPLICATE_COUNT = {{ dup_count }},
          MESSAGE         = '[WARN] ' || {{ dup_count }} || ' duplicate(s) on {{ key_column }}'
      WHERE EXEC_ID    = '{{ invocation_id }}'
        AND MODEL_NAME = '{{ this.name }}'
    {% else %}
      {% do log(
        "[OK] No duplicates on " ~ key_column ~ " in " ~ this.name,
        info=True
      ) %}
    {% endif %}
  {% endif %}
{% endmacro %}
