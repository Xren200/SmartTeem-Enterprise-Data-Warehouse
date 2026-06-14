import os
import logging
import snowflake.connector
from dotenv import load_dotenv

# Determine the directory containing the current script
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

# Load environment variables from .env file (looking at project root or lot2/)
load_dotenv(os.path.join(SCRIPT_DIR, '..', '.env'))
load_dotenv(os.path.join(SCRIPT_DIR, '.env'))
load_dotenv(os.path.join(SCRIPT_DIR, '..', 'lot3', 'dbt', '.env'))

# Ensure the log directory exists
LOG_DIR = os.path.join(SCRIPT_DIR, 'logs')
os.makedirs(LOG_DIR, exist_ok=True)

# Logging configuration using absolute path
logging.basicConfig(
    filename=os.path.join(LOG_DIR, 'install_sid.log'),
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

def execute_sql_file(cursor, file_path, base_name):
    """Execute a complete SQL file for a single database.
        differenciated logic : 
        - STG/WRK : DROP + CREATE (systemic recreation)
        - SOC/TCH : CREATE IF NOT EXISTS (Preservation)
    """
    try:
        cursor.execute(f"USE DATABASE {base_name};")
        with open(file_path, 'r', encoding='utf-8-sig') as f:
            sql_script = f.read()

            if base_name in ['STG', 'WRK']:
                logging.info(f"Database {base_name} detected (volatile): forced recreation.")
                statements = [s.strip() for s in sql_script.split(';') if s.strip()]
                for statement in statements:
                    cursor.execute(statement)
            else:
                logging.info(f"Database {base_name} detected (consistent): conditional creation.")
                statements = [s.strip() for s in sql_script.split(';') if s.strip()]
                for statement in statements:
                    cursor.execute(statement)

        logging.info(f"Script {file_path} executed successfully in {base_name}.")
        print(f"SQL file {os.path.basename(file_path)} executed successfully in {base_name}.")
    except Exception as e:
        logging.error(f"Error executing {file_path}: {e}")
        print(f"Error executing {os.path.basename(file_path)}: {e}")
        raise


def install_sid():
    logging.info("--- Start of SID installation ---")
    print("\n--- Début de l'installation du SID ---")
    conn = None
    try:
        # Connexion à Snowflake avec les variables d'environnement
        conn = snowflake.connector.connect(
            user=os.getenv('SNOWFLAKE_USER'),
            password=os.getenv('SNOWFLAKE_PASSWORD'),
            account=os.getenv('SNOWFLAKE_ACCOUNT'),
            warehouse=os.getenv('SNOWFLAKE_WAREHOUSE'),
            role=os.getenv('SNOWFLAKE_ROLE')
        )
        cursor = conn.cursor()
        logging.info("Connection established successfully.")
        print("Connexion établie avec succès.")

        #===================================================================
        #---------------------------create data bases-----------------------
        #===================================================================

        # List of data bases to create if they don't exist
        bases = ['STG', 'TCH', 'WRK', 'SOC', 'REJ']
        
        for db in bases:
            try:
                # Création conditionnelle (Idempotence)
                cursor.execute(f"CREATE DATABASE IF NOT EXISTS {db};")
                logging.info(f"Database '{db}' verified/created.")
                print(f"Base '{db}' vérifiée/créée.")
            except Exception as e:
                logging.error(f"Error on database {db}: {e}")
                print(f"Erreur sur la base {db}: {e}")
                raise

        logging.info("--- Database installation completed successfully ---")
        print("Installation des bases terminée avec succès.")
        
        #===================================================================
        #---------------------------create tables----------------------------
        #===================================================================

        # Mapping between databases and files (Dynamic absolute paths)
        schema_files = {
            'STG': os.path.join(SCRIPT_DIR, 'sql', 'STG_tables.sql'),
            'TCH': os.path.join(SCRIPT_DIR, 'sql', 'TCH_tables.sql'),
            'WRK': os.path.join(SCRIPT_DIR, 'sql', 'WRK_tables.sql'),
            'SOC': os.path.join(SCRIPT_DIR, 'sql', 'SOC_tables.sql'),
            'REJ': os.path.join(SCRIPT_DIR, 'sql', 'REJ_tables.sql')
        }
        for base, path in schema_files.items():
            if os.path.exists(path):
                execute_sql_file(cursor, path, base)
            else:
                logging.warning(f"File {path} not found.")
                print(f"WARNING: File {path} not found.")

    except Exception as e:
        logging.critical(f"Critical error during execution: {e}")
        print(f"CRITICAL ERROR: {e}")
        raise
    
    finally:
        if conn:
            cursor.close()
            conn.close()
            logging.info("Snowflake connection closed.")
            print("Connexion Snowflake fermée.")

if __name__ == "__main__":
    install_sid()
