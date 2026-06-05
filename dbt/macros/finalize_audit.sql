{% macro finalize_audit() %}
  {#
    on-run-end hook: fires once after all models in the run have finished.
    Reads per-node status from the dbt `results` context variable and explicitly
    sets STATUS='FAILED' for any model that did not succeed.

    Why iterate results instead of relying on STATUS='STARTED' as an implicit signal:
    - We get the actual error message from result.message to store in EXECUTION_LOG.
    - We avoid any ambiguity: the audit record is set by an authoritative dbt result,
      not inferred from a stuck row.

    For error models: pre-hook wrote STATUS='STARTED'; post-hook never ran.
      → WHERE STATUS='STARTED' matches; UPDATE sets STATUS='FAILED' + MESSAGE.
    For skipped models: pre-hook never ran (dbt skips hooks for skipped nodes).
      → WHERE STATUS='STARTED' matches nothing; UPDATE is a safe no-op.
    For success/warning models: post-hook already set STATUS='SUCCESS'/'WARNING'.
      → WHERE STATUS='STARTED' matches nothing; no change.

    The macro uses run_query() so it can loop and issue one UPDATE per failed model.
    It returns nothing; dbt treats the empty return as a no-op.
  #}
  {% if execute %}
    {% for result in results %}
      {% if result.status != 'success' %}

        {% set raw_msg = result.message if result.message else 'dbt status: ' ~ result.status %}
        {% set safe_msg = raw_msg | replace("'", "''") | truncate(490) %}

        {% do run_query(
            "UPDATE TCH.PUBLIC.EXECUTION_LOG"
            ~ " SET STATUS   = 'FAILED',"
            ~ "     ENDED_AT = current_timestamp(),"
            ~ "     MESSAGE  = '" ~ safe_msg ~ "'"
            ~ " WHERE EXEC_ID    = '" ~ invocation_id ~ "'"
            ~ " AND   MODEL_NAME = '" ~ result.node.name ~ "'"
            ~ " AND   STATUS     = 'STARTED'"
        ) %}

        {% do log("[AUDIT] " ~ result.node.name ~ " → FAILED (" ~ result.status ~ ")", info=True) %}

      {% endif %}
    {% endfor %}
  {% endif %}
{% endmacro %}
