{% macro current_treatment_id() %}
  (
    select EXEC_ID
    from TCH.PUBLIC.T_SUIV_TRMT
    where RUN_ID = (
      select RUN_ID
      from TCH.PUBLIC.T_SUIV_RUN
      where INVOCATION_ID = '{{ invocation_id }}'
      order by RUN_STRT_DTTM desc
      limit 1
    )
      and SCRPT_NAME = '{{ this.name }}'
    order by EXEC_STRT_DTTM desc
    limit 1
  )
{% endmacro %}
