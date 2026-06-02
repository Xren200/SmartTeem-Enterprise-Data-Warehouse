import os
import logging
import snowflake.connector
from dotenv import load_dotenv

# Charger les variables du fichier .env
load_dotenv()

# Configuration du Logging
logging.basicConfig(
    filename='lot2/install_sid.log',
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)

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

        # Liste des bases de données à créer
        bases = ['STG', 'TCH', 'WRK', 'SOC']
        
        for db in bases:
            try:
                # Création conditionnelle (Idempotence)
                cursor.execute(f"CREATE DATABASE IF NOT EXISTS {db};")
                logging.info(f"Base '{db}' vérifiée/créée.")
            except Exception as e:
                logging.error(f"Erreur sur la base {db}: {e}")

        logging.info("--- Installation des bases terminée avec succès ---")
        




    except Exception as e:
        logging.critical(f"Erreur critique lors de l'exécution: {e}")
    
    finally:
        if conn:
            cursor.close()
            conn.close()
            logging.info("Connexion Snowflake fermée.")

if __name__ == "__main__":
    install_sid()