{% macro current_treatment_id() %}
  {#
    Return the treatment-level execution id for the current model run.
    Generates a deterministic ID based on the run context (invocation_id + model name).
    The same ID is generated in log_execution_start() for the database INSERT.
  #}
  MD5('{{ invocation_id }}_{{ this.name }}')
{% endmacro %}
