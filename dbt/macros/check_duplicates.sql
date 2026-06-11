{% macro check_duplicates(key_column) %}
  {% if execute %}
    {% set dup_query %}
      SELECT COUNT(*) FROM (
        SELECT {{ key_column }}
        FROM {{ this }}
        GROUP BY {{ key_column }}
        HAVING COUNT(*) > 1
      )
    {% endset %}

    {% set result = run_query(dup_query) %}
    {% set dup_count = result.columns[0].values()[0] %}

    {% if dup_count > 0 %}
      {% do log(
        "[KO] " ~ dup_count ~ " duplicate(s) on " ~ key_column ~ " in " ~ this.name,
        info=True
      ) %}
      UPDATE TCH.PUBLIC.T_SUIV_TRMT
      SET
        EXEC_STTS_CD = 'KO',
        DUPLICATE_COUNT = {{ dup_count }},
        MESSAGE = '{{ dup_count }} duplicate(s) on {{ key_column }}'
      WHERE EXEC_ID = {{ current_treatment_id() }}
    {% else %}
      {% do log("[OK] No duplicates on " ~ key_column ~ " in " ~ this.name, info=True) %}
    {% endif %}
  {% endif %}
{% endmacro %}
