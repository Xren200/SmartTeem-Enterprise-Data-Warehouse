"""
DAG 1 - Installation du SID + déclenchement du pipeline
- Vérifie si les bases Snowflake existent
- Si non : lance install_sid.py
- Si oui : passe directement
- Dans tous les cas : déclenche le DAG 2 (pipeline)
"""

import os
import subprocess
from datetime import datetime

from airflow import DAG
from airflow.providers.standard.operators.bash import BashOperator
from airflow.providers.standard.operators.empty import EmptyOperator
from airflow.providers.standard.operators.python import BranchPythonOperator
from airflow.providers.standard.operators.trigger_dagrun import TriggerDagRunOperator

# Chemins (adaptés automatiquement à la machine de chacun)
PROJECT_ROOT = os.environ.get(
    'SMART_TEEM_PROJECT_ROOT',
    os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
)

LOT2_DIR    = os.path.join(PROJECT_ROOT, 'lot2')
DBT_DIR     = os.path.join(PROJECT_ROOT, 'dbt')
PYTHON_BIN  = os.environ.get('SMART_TEEM_PYTHON_BIN', 'python')
ENV_FILE    = os.path.join(DBT_DIR, '.env')
REQUIRED_DBS = ['STG', 'WRK', 'SOC', 'TCH', 'REJ']


def check_databases(**kwargs):
    """
    Vérifie si toutes les bases requises existent dans Snowflake.
    Retourne l'id de la tâche suivante selon le résultat.
    """
    check_script = f"""
import os, sys
from dotenv import load_dotenv
load_dotenv('{ENV_FILE}')
import snowflake.connector

conn = snowflake.connector.connect(
    user=os.environ['SNOWFLAKE_USER'],
    password=os.environ['SNOWFLAKE_PASSWORD'],
    account=os.environ['SNOWFLAKE_ACCOUNT'],
    warehouse=os.environ['SNOWFLAKE_WAREHOUSE'],
    role=os.environ['SNOWFLAKE_ROLE']
)
cursor = conn.cursor()
cursor.execute('SHOW DATABASES')
existing_dbs = [row[1].upper() for row in cursor.fetchall()]
conn.close()

required = {REQUIRED_DBS}
missing = [db for db in required if db not in existing_dbs]

if missing:
    print(f'Bases manquantes : {{missing}}')
    sys.exit(1)
else:
    print('Toutes les bases existent.')
    sys.exit(0)
"""
    result = subprocess.run(
        [PYTHON_BIN, '-c', check_script],
        capture_output=True, text=True
    )
    print(result.stdout)
    print(result.stderr)

    if result.returncode == 0:
        return 'skip_install'
    return 'install_sid'


with DAG(
    dag_id='smart_teem_install',
    description='Vérifie les bases Snowflake, installe si besoin, puis déclenche le pipeline',
    schedule_interval=None,   # Déclenchement manuel uniquement # schedule pour airflow 3.*
    start_date=datetime(2026, 1, 1),
    catchup=False, 
    tags=['smart_teem', 'installation'],
) as dag:

    # Branchement : installation nécessaire ou pas ?
    check = BranchPythonOperator(
        task_id='check_databases',
        python_callable=check_databases,
    )

    # Branche 1 : bases absentes → lancer l'installation
    # DEBUG : éliminer les retour chariot \r (échappé) susceptibles d'être présents implicitement dans .env
    install = BashOperator(
        task_id='install_sid',
        bash_command=f"""
            set -e
            export $(grep -v '^#' {ENV_FILE} | sed 's/\\r//' | xargs) 
            cd {LOT2_DIR}
            {PYTHON_BIN} install_sid.py
        """,
    )

    # Branche 2 : bases déjà présentes → rien à faire
    skip = EmptyOperator(
        task_id='skip_install',
    )

    # Dans tous les cas : déclencher le DAG pipeline
    trigger = TriggerDagRunOperator(
        task_id='trigger_pipeline',
        trigger_dag_id='smart_teem_pipeline',
        wait_for_completion=False,
        trigger_rule='none_failed_min_one_success',
    )

    check >> [install, skip] >> trigger
