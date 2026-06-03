import os
import logging
import pandas as pd
import snowflake.connector
from snowflake.connector.pandas_tools import write_pandas
from dotenv import load_dotenv

load_dotenv()

logging.basicConfig(
    filename='logs/ingest_stg.log',
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

# Chemin vers les données
DATA_DIR = '../Inputs_Projets_NF26_AI07/Data Hospital'

# Mapping : préfixe fichier -> (table STG, type de chargement)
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
    return snowflake.connector.connect(
        user=os.getenv('SNOWFLAKE_USER'),
        password=os.getenv('SNOWFLAKE_PASSWORD'),
        account=os.getenv('SNOWFLAKE_ACCOUNT'),
        warehouse=os.getenv('SNOWFLAKE_WAREHOUSE'),
        role=os.getenv('SNOWFLAKE_ROLE'),
        database='STG',
        schema='PUBLIC'
    )


def load_file(conn, file_path, table_name, load_type):
    try:
        df = pd.read_csv(file_path, sep=';', encoding='utf-8', dtype=str)
        df.columns = [col.upper() for col in df.columns]

        # Fix colonnes mal nommées dans les fichiers source
        column_renames = {
            'HOSPITALISATION': {
                'ID_CONSULT_HOSPI': 'ID_CONSULT',
                'NO_CHAMBRE_HOSPI': 'NO_CHAMBRE'
            }
        }
        if table_name in column_renames:
            df = df.rename(columns=column_renames[table_name])

        cursor = conn.cursor()
        cursor.execute(f"USE WAREHOUSE {os.getenv('SNOWFLAKE_WAREHOUSE')};")

        if load_type == 'full':
            cursor.execute(f'TRUNCATE TABLE STG.PUBLIC."{table_name}"')
            logging.info(f'Table {table_name} truncated (full load).')

        success, _, nrows, _ = write_pandas(
            conn, df, table_name,
            database='STG',
            schema='PUBLIC',
            quote_identifiers=False
        )

        if success:
            logging.info(f'{nrows} rows inserted into {table_name} from {os.path.basename(file_path)}.')
        else:
            logging.error(f'Failed to insert into {table_name} from {file_path}.')

        cursor.close()

    except Exception as e:
        logging.error(f'Error loading {file_path} into {table_name}: {e}')


def ingest_stg():
    logging.info('--- Start of STG ingestion ---')
    conn = None
    try:
        # Récupère tous les dossiers BDD_HOSPITAL_YYYYMMDD triés par date
        folders = sorted([
            f for f in os.listdir(DATA_DIR)
            if os.path.isdir(os.path.join(DATA_DIR, f)) and f.startswith('BDD_HOSPITAL_')
        ])

        logging.info(f'{len(folders)} folder(s) to process: {folders}')

        conn = get_connection()
        logging.info('Connection established successfully.')

        for folder in folders:
            folder_path = os.path.join(DATA_DIR, folder)
            logging.info(f'--- Processing folder: {folder} ---')

            for file_prefix, (table_name, load_type) in FILE_CONFIG.items():
                matching = [
                    f for f in os.listdir(folder_path)
                    if f.upper().startswith(file_prefix) and f.endswith('.txt')
                ]

                if not matching:
                    logging.warning(f'No file found for {file_prefix} in {folder}.')
                    continue

                file_path = os.path.join(folder_path, matching[0])
                load_file(conn, file_path, table_name, load_type)

    except Exception as e:
        logging.critical(f'Critical error: {e}')

    finally:
        if conn:
            conn.close()
            logging.info('Connection closed.')

    logging.info('--- STG ingestion completed ---')


if __name__ == '__main__':
    ingest_stg()
