-- TCH derived models
-- These are optional summary views built from the technical tracking tables
-- They provide convenient analysis and reporting on pipeline performance

-- dbt_project.yml note:
-- 3_tch models should be materialized as 'table' or 'view'
-- and have +pre-hook and +post-hook disabled (they are derived summaries, not core log tables)
