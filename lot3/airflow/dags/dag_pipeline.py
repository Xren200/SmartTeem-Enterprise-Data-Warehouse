"""
DAG 2 - Pipeline quotidien : Ingestion STG + Alimentation DWH
Étape 1 : ingest_stg.py  → charge les fichiers .txt dans STG
Étape 2 : dbt build      → transforme STG → WRK → SOC et exécute les tests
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
DBT_DIR     = os.path.join(PROJECT_ROOT, 'lot3', 'dbt')
PYTHON_BIN  = os.environ.get('SMART_TEEM_PYTHON_BIN', 'python')
DBT_BIN     = os.environ.get('SMART_TEEM_DBT_BIN', 'dbt')
ENV_FILE    = os.path.join(PROJECT_ROOT, '.env')

with DAG(
    dag_id='smart_teem_pipeline',
    description='Ingestion STG + alimentation WRK/SOC via dbt',
    schedule='@daily',
    start_date=datetime(2026, 4, 29),
    catchup=False, # DEBUG : catchup=True exécute les runs du 29/04 à current_date() alors que les données source vont jusqu'au 10/05 (tout run au delà est invalide ; échoue ou s'exécute sans charger de données)
    tags=['smart_teem', 'pipeline'],
) as dag:
    # DEBUG : supprimer les retours chariot \r (échappés)
    ingest_stg = BashOperator(
        task_id='ingest_stg',
        bash_command=f"""
            set -e
            echo "=== Chargement des variables d'environnement ==="
            set -a
            eval "$(sed 's/\\r//' {ENV_FILE})"
            set +a

            echo "=== Lancement de ingest_stg.py ==="
            cd {LOT2_DIR}
            {PYTHON_BIN} ingest_stg.py

            echo "=== Ingestion STG terminée ==="
        """,
    )

    dbt_build = BashOperator(
        task_id='dbt_build',
        bash_command=f"""
            set -e
            echo "=== Chargement des variables d'environnement ==="
            set -a
            eval "$(sed 's/\\r//' {ENV_FILE})"
            set +a

            echo "=== Lancement de dbt build ==="
            cd {DBT_DIR}
            export DBT_PROFILES_DIR={DBT_DIR}
            {DBT_BIN} build

            echo "=== dbt build terminé ==="
        """,
    )

    # Ordre d'exécution : ingest_stg doit finir avant dbt_build
    # dbt build instead of run to execute models and tests in one step
    ingest_stg >> dbt_build
