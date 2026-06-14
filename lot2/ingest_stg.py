import os
import uuid
import logging
import pandas as pd
import snowflake.connector
from snowflake.connector.pandas_tools import write_pandas
from dotenv import load_dotenv

# Déterminer le dossier contenant le script actuel (lot2/)
# Determine the directory containing the current script
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

# Charger les variables du fichier .env (en cherchant à la racine du projet ou dans lot2/)
# Load environment variables from .env file (looking at project root or lot2/)
load_dotenv(os.path.join(SCRIPT_DIR, '..', '.env'))
load_dotenv(os.path.join(SCRIPT_DIR, '.env'))
load_dotenv(os.path.join(SCRIPT_DIR, '..', 'lot3', 'dbt', '.env'))

# S'assurer de la présence du dossier de logs
# Ensure the log directory exists
LOG_DIR = os.path.join(SCRIPT_DIR, 'logs')
os.makedirs(LOG_DIR, exist_ok=True)

# Configuration du Logging (Chemin absolu vers le fichier de logs)
# Logging configuration using absolute path
logging.basicConfig(
    filename=os.path.join(LOG_DIR, 'ingest_stg.log'),
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

# Chemin vers les données (Chemin absolu dynamique)
# Path to source data directory (Dynamic absolute path)
DATA_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, '..', 'Inputs_Projets_NF26_AI07', 'Data Hospital'))

# Mapping : préfixe fichier -> (table STG, type de chargement)
# Mapping: file prefix -> (STG table name, load type)
FILE_CONFIG = {
    'CHAMBRE':         ('CHAMBRE',         'full'),
    'PERSONNEL':       ('PERSONNEL',       'full'),
    'MEDICAMENT':      ('MEDICAMENT',      'full'),
    'PATIENT':         ('PATIENT',         'delta'),
    'CONSULTATION':    ('CONSULTATION',    'delta'),
    'TRAITEMENT':      ('TRAITEMENT',      'delta'),
    'HOSPITALISATION': ('HOSPITALISATION', 'delta'),
}


def get_connection():
    """Établit une connexion avec Snowflake / Establishes a Snowflake connection."""
    return snowflake.connector.connect(
        user=os.getenv('SNOWFLAKE_USER'),
        password=os.getenv('SNOWFLAKE_PASSWORD'),
        account=os.getenv('SNOWFLAKE_ACCOUNT'),
        warehouse=os.getenv('SNOWFLAKE_WAREHOUSE'),
        role=os.getenv('SNOWFLAKE_ROLE'),
        database='STG',
        schema='PUBLIC'
    )


def is_file_already_loaded(conn, file_name):
    """
    Vérifie si le fichier a déjà été chargé avec succès dans TCH.PUBLIC.LOAD_LOG.
    Checks if the file has already been successfully loaded according to TCH.PUBLIC.LOAD_LOG.
    """
    try:
        cursor = conn.cursor()
        # On utilise une requête paramétrée pour éviter les injections SQL
        # Use a parameterized query to check for prior successful loading of this specific file
        cursor.execute(
            "SELECT COUNT(*) FROM TCH.PUBLIC.LOAD_LOG WHERE SOURCE_FILE = %s AND STATUS = 'SUCCESS';",
            (file_name,)
        )
        count = cursor.fetchone()[0]
        cursor.close()
        return count > 0
    except Exception as e:
        logging.warning(f"Impossible de vérifier l'historique de chargement pour {file_name} : {e}")
        # En cas d'erreur de vérification, on retourne False par sécurité
        # In case of verification error, default to False to allow reprocessing
        return False


def get_table_row_count(conn, table_name):
    """Return the current STG row count for a table."""
    try:
        cursor = conn.cursor()
        cursor.execute(f'SELECT COUNT(*) FROM STG.PUBLIC."{table_name}"')
        count = cursor.fetchone()[0]
        cursor.close()
        return int(count)
    except Exception as e:
        logging.warning(f"Unable to count rows in {table_name}: {e}")
        return 0


def log_load_start(conn, load_id, file_name, table_name):
    """
    Enregistre le début du processus d'ingestion dans TCH.PUBLIC.LOAD_LOG.
    Records the start of the ingestion process in TCH.PUBLIC.LOAD_LOG.
    """
    try:
        cursor = conn.cursor()
        cursor.execute(
            """
            INSERT INTO TCH.PUBLIC.LOAD_LOG (LOAD_ID, SOURCE_FILE, TARGET_BASE, TARGET_TABLE, STARTED_AT, STATUS)
            VALUES (%s, %s, 'STG', %s, CURRENT_TIMESTAMP(), 'STARTED');
            """,
            (load_id, file_name, table_name)
        )
        cursor.close()
    except Exception as e:
        logging.error(f"Impossible d'enregistrer le début du chargement pour {file_name} : {e}")


def log_load_end(conn, load_id, status, rows_processed=0, message=None):
    """
    Enregistre la fin (succès ou échec) du processus dans TCH.PUBLIC.LOAD_LOG.
    Updates the execution status of the load log with either SUCCESS or FAILED.
    """
    try:
        cursor = conn.cursor()
        cursor.execute(
            """
            UPDATE TCH.PUBLIC.LOAD_LOG
            SET STATUS = %s, ENDED_AT = CURRENT_TIMESTAMP(), ROWS_PROCESSED = %s, MESSAGE = %s
            WHERE LOAD_ID = %s;
            """,
            (status, rows_processed, message, load_id)
        )
        cursor.close()
    except Exception as e:
        logging.error(f"Impossible de mettre à jour la fin de chargement pour le load {load_id} : {e}")


def load_file(conn, file_path, table_name, load_type, force_reload=False):
    """
    Charge un fichier individuel dans sa table cible STG.
    Loads an individual file into its target STG table.
    """
    file_name = os.path.basename(file_path)

    # Pour les chargements incrémentaux (delta), assurer l'idempotence
    # For incremental loads (delta), guarantee idempotence by checking load history
    if load_type == 'delta':
        if is_file_already_loaded(conn, file_name) and not force_reload:
            msg = f"Fichier {file_name} déjà chargé avec succès. Chargement ignoré pour garantir l'idempotence."
            logging.info(msg)
            print(msg)
            return
        if force_reload:
            msg = (
                f"Table {table_name} was empty at run start. Force reloading {file_name} "
                "despite LOAD_LOG history."
            )
            logging.info(msg)
            print(msg)

    # Génération d'un identifiant unique d'exécution
    # Generate a unique execution tracking ID
    load_id = str(uuid.uuid4())
    log_load_start(conn, load_id, file_name, table_name)

    try:
        df = pd.read_csv(file_path, sep=';', encoding='utf-8', dtype=str)
        df.columns = [col.upper() for col in df.columns]

        # Fix colonnes mal nommées dans les fichiers source
        # Fix misnamed source columns for HOSPITALISATION
        column_renames = {
            'HOSPITALISATION': {
                'ID_CONSULT_HOSPI': 'ID_CONSULT',
                'NO_CHAMBRE_HOSPI': 'NO_CHAMBRE'
            }
        }
        if table_name in column_renames:
            df = df.rename(columns=column_renames[table_name])

        cursor = conn.cursor()
        # S'assurer d'utiliser le bon entrepôt virtuel configuré (avec gestion de repli)
        # Set warehouse context (with fallback)
        try:
            cursor.execute(f"USE WAREHOUSE {os.getenv('SNOWFLAKE_WAREHOUSE')};")
        except Exception as wh_err:
            fallback_warehouse = 'COMPUTE_WH'
            fallback_msg = (
                f"WARNING: Warehouse '{os.getenv('SNOWFLAKE_WAREHOUSE')}' could not be set. "
                f"Attempting fallback to '{fallback_warehouse}'... Error: {wh_err}"
            )
            logging.warning(fallback_msg)
            print(fallback_msg)
            try:
                cursor.execute(f"USE WAREHOUSE {fallback_warehouse};")
                print(f"SUCCESS: Fell back to warehouse '{fallback_warehouse}'.")
            except Exception as fb_err:
                raise Exception(
                    f"Failed to set both configured warehouse '{os.getenv('SNOWFLAKE_WAREHOUSE')}' "
                    f"and fallback warehouse '{fallback_warehouse}'. Error: {fb_err}"
                )

        # Chargement complet (Full Load) : Troncature de la table avant insertion
        # Full Load: Truncate the table before inserting fresh rows
        if load_type == 'full':
            cursor.execute(f'TRUNCATE TABLE STG.PUBLIC."{table_name}"')
            logging.info(f'Table {table_name} truncated (full load).')

        # Écriture dans Snowflake via l'API pandas
        # Bulk-insert into Snowflake via write_pandas API
        success, _, nrows, _ = write_pandas(
            conn, df, table_name,
            database='STG',
            schema='PUBLIC',
            quote_identifiers=False
        )

        if success:
            msg = f'{nrows} rows successfully inserted into {table_name} from {file_name}.'
            logging.info(msg)
            print(msg)
            log_load_end(conn, load_id, 'SUCCESS', rows_processed=int(nrows))
        else:
            msg = f'Failed to insert into {table_name} from {file_name}.'
            logging.error(msg)
            print(msg)
            log_load_end(conn, load_id, 'FAILED', message=msg)

        cursor.close()

    except Exception as e:
        error_msg = str(e)
        logging.error(f'Error loading {file_path} into {table_name}: {error_msg}')
        print(f"Error loading {file_name}: {error_msg}")
        log_load_end(conn, load_id, 'FAILED', message=error_msg)


def ingest_stg():
    """Orchestre le processus global de chargement / Orchestrates the ingestion pipeline."""
    logging.info('--- Start of STG ingestion ---')
    conn = None
    try:
        # Récupère tous les dossiers BDD_HOSPITAL_YYYYMMDD triés par date
        # Retrieve and sort daily directories alphabetically (chronologically)
        folders = sorted([
            f for f in os.listdir(DATA_DIR)
            if os.path.isdir(os.path.join(DATA_DIR, f)) and f.startswith('BDD_HOSPITAL_')
        ])

        logging.info(f'{len(folders)} folder(s) to process: {folders}')

        conn = get_connection()
        logging.info('Connection established successfully.')

        force_reload_delta_tables = {
            table_name
            for table_name, load_type in FILE_CONFIG.values()
            if load_type == 'delta' and get_table_row_count(conn, table_name) == 0
        }
        if force_reload_delta_tables:
            logging.info(
                "Delta tables empty at run start; force reload enabled for: "
                f"{sorted(force_reload_delta_tables)}"
            )

        for folder in folders:
            folder_path = os.path.join(DATA_DIR, folder)
            logging.info(f'--- Processing folder: {folder} ---')
            print(f"\n--- Dossier en cours d'ingestion : {folder} ---")

            for file_prefix, (table_name, load_type) in FILE_CONFIG.items():
                matching = [
                    f for f in os.listdir(folder_path)
                    if f.upper().startswith(file_prefix) and f.endswith('.txt')
                ]

                if not matching:
                    logging.warning(f'No file found for {file_prefix} in {folder}.')
                    continue

                file_path = os.path.join(folder_path, matching[0])
                load_file(
                    conn,
                    file_path,
                    table_name,
                    load_type,
                    force_reload=table_name in force_reload_delta_tables
                )

    except Exception as e:
        logging.critical(f'Critical error: {e}')
        print(f"Critical error during pipeline execution: {e}")

    finally:
        if conn:
            conn.close()
            logging.info('Connection closed.')

    logging.info('--- STG ingestion completed ---')
    print("\n--- Processus d'ingestion STG terminé ---")


if __name__ == '__main__':
    ingest_stg()
