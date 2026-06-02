import os
import logging
import snowflake.connector
from dotenv import load_dotenv

# Charger les variables du fichier .env
load_dotenv()

# Configuration du Logging
logging.basicConfig(
    filename='logs/install_sid.log',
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
        with open(file_path, 'r') as f:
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
    except Exception as e:
        logging.error(f"Error executing {file_path}: {e}")


def install_sid():
    logging.info("--- Start of SID installation ---")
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

        #===================================================================
        #---------------------------create data bases-----------------------
        #===================================================================

        # List of data bases to create if they don't exist
        bases = ['STG', 'TCH', 'WRK', 'SOC']
        
        for db in bases:
            try:
                # Création conditionnelle (Idempotence)
                cursor.execute(f"CREATE DATABASE IF NOT EXISTS {db};")
                logging.info(f"Database '{db}' verified/created.")
            except Exception as e:
                logging.error(f"Error on database {db}: {e}")

        logging.info("--- Database installation completed successfully ---")
        
        #===================================================================
        #---------------------------create tables----------------------------
        #===================================================================

        # Mapping entre bases et fichiers
        schema_files = {
            'STG': 'sql/STG_tables.sql',
            'TCH': 'sql/TCH_tables.sql',
            'WRK': 'sql/WRK_tables.sql',
            'SOC': 'sql/SOC_tables.sql'
        }
        for base, path in schema_files.items():
            if os.path.exists(path):

                execute_sql_file(cursor, path, base)
            else:
                logging.warning(f"File {path} not found.")
        # tables of STG




    except Exception as e:
        logging.critical(f"Critical error during execution: {e}")
    
    finally:
        if conn:
            cursor.close()
            conn.close()
            logging.info("Snowflake connection closed.")

if __name__ == "__main__":
    install_sid()