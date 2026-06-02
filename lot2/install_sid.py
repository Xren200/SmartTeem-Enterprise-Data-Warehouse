import os
import logging
import snowflake.connector
from dotenv import load_dotenv

# Charger les variables du fichier .env
load_dotenv()

# Configuration du Logging
logging.basicConfig(
    filename='lot2/logs/install_sid.log',
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

def execute_sql_file(cursor, file_path, base_name):
    """Exécute un fichier SQL complet pour une base donnée."""
    try:
        cursor.execute(f"USE DATABASE {base_name};")
        with open(file_path, 'r') as f:
            sql_script = f.read()
            # Snowflake permet d'exécuter plusieurs commandes séparées par ';'
            cursor.execute_many(sql_script) 
        logging.info(f"Script {file_path} exécuté avec succès dans {base_name}.")
    except Exception as e:
        logging.error(f"Erreur lors de l'exécution de {file_path}: {e}")

def install_sid():
    logging.info("--- Début de l'installation du SID ---")    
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
        logging.info("Connexion établie avec succès.")

        #===================================================================
        #---------------------------create data bases-----------------------
        #===================================================================

        # List of data bases to create if they don't exist
        bases = ['STG', 'TCH', 'WRK', 'SOC']
        
        for db in bases:
            try:
                # Création conditionnelle (Idempotence)
                cursor.execute(f"CREATE DATABASE IF NOT EXISTS {db};")
                logging.info(f"Base '{db}' vérifiée/créée.")
            except Exception as e:
                logging.error(f"Erreur sur la base {db}: {e}")

        logging.info("--- Installation des bases terminée avec succès ---")
        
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
                logging.warning(f"Fichier {path} introuvable.")
        # tables of STG




    except Exception as e:
        logging.critical(f"Erreur critique lors de l'exécution: {e}")
    
    finally:
        if conn:
            cursor.close()
            conn.close()
            logging.info("Connexion Snowflake fermée.")

if __name__ == "__main__":
    install_sid()