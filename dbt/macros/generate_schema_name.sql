{% macro generate_schema_name(custom_schema_name, node) -%}
  {#
    Why this macro exists:
    By default, dbt concatenates target.schema (profiles.yml) with +schema (dbt_project.yml)
    using an underscore. With target.schema=PUBLIC and +schema=PUBLIC, dbt produces
    PUBLIC_PUBLIC instead of PUBLIC.

    This macro overrides that behaviour: when a model declares a custom schema, it is
    returned as-is with no concatenation. When no custom schema is declared, the
    target schema from profiles.yml is used as the fallback.

    Alternative: remove +schema from dbt_project.yml entirely — dbt then uses
    target.schema=PUBLIC directly and no concatenation occurs. This works as long as
    every model targets the same PUBLIC schema.

    Why this macro is the correct long-term approach:
    The moment any layer targets a different schema (e.g. +schema: STAGING for 1_stg),
    dbt would produce PUBLIC_STAGING without this macro. With it, the declared schema
    is always used as-is, regardless of what target.schema is set to in profiles.yml.
  #}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
