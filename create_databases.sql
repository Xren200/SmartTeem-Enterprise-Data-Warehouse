-- ============================================================
-- Creation des bases du SID (idempotent)
-- A executer une seule fois au deploiement (install_sid.py)
-- ============================================================

CREATE DATABASE IF NOT EXISTS STG;   -- Staging / ODS  (tables RAW, recreees a chaque run)
CREATE DATABASE IF NOT EXISTS WRK;   -- Travail        (tables intermediaires, gerees par dbt)
CREATE DATABASE IF NOT EXISTS SOC;   -- Socle / Vue    (couche persistante historisee, jamais recreee)
CREATE DATABASE IF NOT EXISTS TCH;   -- Technique      (tracabilite d'execution, jamais recreee)
