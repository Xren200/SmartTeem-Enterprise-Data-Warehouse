"""
DAG 2 - Pipeline quotidien : Ingestion STG + Alimentation DWH
Étape 1 : ingest_stg.py  → charge les fichiers .txt dans STG
Étape 2 : dbt run        → transforme STG → WRK → SOC
"""

import os
from datetime import datetime
from airflow import DAG
from airflow.operators.bash import BashOperator

# Chemin racine du projet (à adapter si besoin via variable d'env)
PROJECT_ROOT = os.environ.get(
    'SMART_TEEM_PROJECT_ROOT',
    os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
)

LOT2_DIR    = os.path.join(PROJECT_ROOT, 'lot2')
DBT_DIR     = os.path.join(PROJECT_ROOT, 'dbt')
VENV_PYTHON = os.path.join(LOT2_DIR, 'venv', 'bin', 'python')
VENV_DBT    = os.path.join(LOT2_DIR, 'venv', 'bin', 'dbt')
ENV_FILE    = os.path.join(LOT2_DIR, '.env')

with DAG(
    dag_id='smart_teem_pipeline',
    description='Ingestion STG + alimentation WRK/SOC via dbt',
    schedule_interval='@daily',
    start_date=datetime(2026, 4, 29),
    catchup=True,
    tags=['smart_teem', 'pipeline'],
) as dag:

    ingest_stg = BashOperator(
        task_id='ingest_stg',
        bash_command=f"""
            set -e
            echo "=== Chargement des variables d'environnement ==="
            export $(grep -v '^#' {ENV_FILE} | xargs)

            echo "=== Lancement de ingest_stg.py ==="
            cd {LOT2_DIR}
            {VENV_PYTHON} ingest_stg.py

            echo "=== Ingestion STG terminée ==="
        """,
    )

    dbt_run = BashOperator(
        task_id='dbt_run',
        bash_command=f"""
            set -e
            echo "=== Chargement des variables d'environnement ==="
            export $(grep -v '^#' {ENV_FILE} | xargs)

            echo "=== Lancement de dbt run ==="
            cd {DBT_DIR}
            export DBT_PROFILES_DIR={DBT_DIR}
            {VENV_DBT} run

            echo "=== dbt run terminé ==="
        """,
    )

    # Ordre d'exécution : ingest_stg doit finir avant dbt_run
    ingest_stg >> dbt_run
