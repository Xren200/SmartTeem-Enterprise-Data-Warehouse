{% macro current_treatment_id() %}
  {#
    Return the treatment-level execution id for the current model run.
    This is the TRMT_ID written by log_execution_start() into TCH.PUBLIC.T_SUIVI_TRMT.
  #}
  {% if execute %}
    {% set query %}
      select TRMT_ID
      from TCH.PUBLIC.T_SUIVI_TRMT
      where RUN_ID = '{{ invocation_id }}'
        and MODEL_NAME = '{{ this.name }}'
        and STATUS = 'STARTED'
      order by STARTED_AT desc
      limit 1
    {% endset %}

    {% set result = run_query(query) %}
    {% if result is none or result.columns[0].values() | length == 0 %}
      {% do exceptions.raise_compiler_error(
          'Unable to resolve current treatment TRMT_ID for model ' ~ this.name ~
          '. Make sure log_execution_start() is configured as a pre-hook.'
      ) %}
    {% endif %}

    {% set trmt_id = result.columns[0].values()[0] %}
    '{{ trmt_id }}'
  {% else %}
    '00000000-0000-0000-0000-000000000000'
  {% endif %}
{% endmacro %}
