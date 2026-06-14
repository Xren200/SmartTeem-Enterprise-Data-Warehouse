{% macro finalize_audit() %}
  {% set audited_commands = ['run', 'build', 'test'] %}
  {% if execute and flags.WHICH in audited_commands %}
    {% set run_result = run_query(
      "SELECT RUN_ID FROM TCH.PUBLIC.T_SUIV_RUN"
      ~ " WHERE INVOCATION_ID = '" ~ invocation_id ~ "'"
    ) %}
    {% if run_result.rows | length == 0 %}
      {% do log("[TCH] No run row found for INVOCATION_ID=" ~ invocation_id[:8], info=True) %}
      {{ return('') }}
    {% endif %}

    {% set run_id = run_result.columns[0].values()[0] %}
    {% for result in results %}
      {% if result.status not in ['success', 'pass'] %}
        {% set raw_msg = result.message if result.message else 'dbt status: ' ~ result.status %}
        {% set safe_msg = raw_msg | replace("'", "''") | truncate(990) %}
        {% do run_query(
          "UPDATE TCH.PUBLIC.T_SUIV_TRMT"
          ~ " SET EXEC_STTS_CD = 'KO',"
          ~ " EXEC_END_DTTM = current_timestamp(),"
          ~ " MESSAGE = '" ~ safe_msg ~ "'"
          ~ " WHERE RUN_ID = " ~ run_id
          ~ " AND SCRPT_NAME = '" ~ result.node.name ~ "'"
          ~ " AND EXEC_STTS_CD = 'ENC'"
        ) %}
      {% endif %}
    {% endfor %}

    {% set run_status = namespace(value='OK') %}
    {% for result in results %}
      {% if result.status not in ['success', 'pass'] %}
        {% set run_status.value = 'KO' %}
      {% endif %}
    {% endfor %}

    {% set failed_exec_result = run_query(
      "SELECT COUNT(*) FROM TCH.PUBLIC.T_SUIV_TRMT"
      ~ " WHERE RUN_ID = " ~ run_id
      ~ " AND EXEC_STTS_CD = 'KO'"
    ) %}
    {% if failed_exec_result.columns[0].values()[0] | int > 0 %}
      {% set run_status.value = 'KO' %}
    {% endif %}

    {% do run_query(
      "UPDATE TCH.PUBLIC.T_SUIV_RUN"
      ~ " SET RUN_END_DTTM = current_timestamp(),"
      ~ " RUN_STTS_CD = '" ~ run_status.value ~ "'"
      ~ " WHERE RUN_ID = " ~ run_id
    ) %}

    {% do log("[TCH] Run finalized: RUN_ID=" ~ run_id ~ " | STATUS=" ~ run_status.value, info=True) %}
  {% endif %}
{% endmacro %}
