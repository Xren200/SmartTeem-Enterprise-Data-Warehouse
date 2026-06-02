# Lot 2 : Ingestion des données et alimentation du datawarehouse (partie 1)

## Lot 2.1 Installation du SID :
* Développement du script de création des bases de données: install_sid.py
    * a python script to create BDDs. We have to connect to snowflake first:
        pip install snowflake-connector-python 
    * we put the slowflake account config info in a .env to access it securely
        pip install dotenv
    
    the .env file will look like this: 
        SNOWFLAKE_USER=User_name
        SNOWFLAKE_PASSWORD=password
        SNOWFLAKE_ACCOUNT=account_id
        SNOWFLAKE_WAREHOUSE=PROJET_SID_WH
        SNOWFLAKE_ROLE=SYSADMIN

    the account_id, you can from the url you received in the email with the snowflake invitation from May:  
    https://zyjoujz-jx87667.snowflakecomputing.com/console/login
    => account_id = zyjoujz-jx87667
    
    * we will use 'logging' to handle the logs in python









    * Développement des scripts de création des tables (un script par base de données)
    * Développement du scripts ‘install_sid.py’ d’exécution de l’installation du SID


NB : Le traitement d’installation n’est pas quotidien. Il est fait une seule fois au déploiement du projet.
* Le script d’installation doit être idempotent.
* Il doit toujours se terminer sans erreur.
* Les bases de données ne sont pas recréées si elles existent déjà
* Les tables de STG et de WRK sont recréées. (elles peuvent être gérées par dbt)
* Les tables SOC et TCH ne sont pas recréées si elles existent déjà
* Les installations doivent être tracées dans un fichier .log



* Lot 2.2 Ingestion des données :
    * Développement des scripts d’alimentation des tables de STG
    *  Ils permettent de charger les fichiers txt dans les tables RAW dans snowflake.

* Lot 2.3 Alimentation du datawarehouse (partie 1) :
    * Développement des macros de suivi d’exécution de traitements à exécuter au début et à la fin de chaque model.
    * Développement des models .sql d’alimentation des tables WRK et SOC pour les tables :
        * ROOM
        * PARTY
        * MEDICINE