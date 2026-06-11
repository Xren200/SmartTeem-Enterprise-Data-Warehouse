{% macro init_run_start() %}
  {% set audited_commands = ['run', 'build', 'test'] %}
  {% if execute and flags.WHICH in audited_commands %}
    {% do run_query(
      "INSERT INTO TCH.PUBLIC.T_SUIV_RUN "
      ~ "(RUN_ID, RUN_STRT_DTTM, RUN_STTS_CD, INVOCATION_ID) "
      ~ "SELECT TCH.PUBLIC.SEQ_RUN_ID.nextval, current_timestamp(), 'ENC', "
      ~ "'" ~ invocation_id ~ "'"
    ) %}

    {% do log("[TCH] Run initialized: INVOCATION_ID=" ~ invocation_id[:8], info=True) %}
  {% endif %}
{% endmacro %}
