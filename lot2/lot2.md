# Lot 2: Data Ingestion and Data Warehouse Loading (Part 1)

## structure of the folder
lot2/
├── install_sid.py           # Orchestrateur principal|
├── logs/
│   ├── install_sid.log      
├── .env                     # Secrets
├── sql/
│   ├── STG_tables.sql       # Script SQL pour STG
│   ├── TCH_tables.sql       # Script SQL pour TCH
│   ├── WRK_tables.sql       # Script SQL pour WRK
│   └── SOC_tables.sql       # Script SQL pour SOC
|
└── lot2.md                  # for documentation purposes

## Lot 2.1 - SID Installation
This phase prepares the Snowflake environment and installs the SID once during deployment.

### Objectives
- Create the project databases.
- Keep the installation idempotent.
- Record actions in a log file.

### Main file
- `install_sid.py`: Python script to install the SID.

### Prerequisites
1. Install the Snowflake connector:
```bash
pip install snowflake-connector-python
```
2. Install environment variable support:
```bash
pip install python-dotenv
```

### Configuration
Create a `.env` file at the project root with the following variables:
```env
SNOWFLAKE_USER=User_name
SNOWFLAKE_PASSWORD=password
SNOWFLAKE_ACCOUNT=account_id
SNOWFLAKE_WAREHOUSE=PROJET_SID_WH
SNOWFLAKE_ROLE=SYSADMIN
```
- `SNOWFLAKE_ACCOUNT` must be the exact identifier of your Snowflake account.
- Example Snowflake login URL:
  `https://zyjoujz-jx87667.snowflakecomputing.com/console/login`
  => `SNOWFLAKE_ACCOUNT=zyjoujz-jx87667`

### Expected behavior
- The script should only be executed once during deployment.
- Installation is not a daily process.
- The script must remain idempotent:
  - databases should not be recreated if they already exist.
  - STG and WRK tables are recreated (they can be handled by dbt).
  - SOC and TCH tables should not be recreated if they already exist.
- All actions must be logged in a `.log` file.

### Deliverables
- Database creation script.
- Table creation scripts.
- `install_sid.py` script to run the installation.


## Lot 2.2 - Data Ingestion
This phase loads source files into STG tables in Snowflake.

### Objectives
- Develop scripts to populate staging tables (`STG`).
- Load `.txt` files (semicolon-separated, UTF-8) into Snowflake STG tables.

### Main file
- `ingest_stg.py`: Python script to ingest all source files into STG.

### Prerequisites
Install the required dependencies (in addition to Lot 2.1):
```bash
pip install "snowflake-connector-python[pandas]"
pip install pandas
```

### Source files
The source data is located in `../Inputs_Projets_NF26_AI07/Data Hospital/`.
It contains one folder per day, named `BDD_HOSPITAL_YYYYMMDD`, each containing 7 files:
- `CHAMBRE_YYYYMMDD.txt` → `STG.CHAMBRE` (**full**: truncate + reload each run)
- `PERSONNEL_YYYYMMDD.txt` → `STG.PERSONNEL` (**full**)
- `MEDICAMENT_YYYYMMDD.txt` → `STG.MEDICAMENT` (**full**)
- `PATIENT_YYYYMMDD.txt` → `STG.PATIENT` (**delta**: insert only)
- `CONSULTATION_YYYYMMDD.txt` → `STG.CONSULTATION` (**delta**)
- `TRAITEMENT_YYYYMMDD.txt` → `STG.TRAITEMENT` (**delta**)
- `HOSPITALISATION_YYYYMMDD.txt` → `STG.HOSPITALISATION` (**delta**)

### ⚠️ Known issues & fixes applied

#### 1. Warehouse name
The `.env` variable `SNOWFLAKE_WAREHOUSE` must match the **exact** warehouse name in your Snowflake account.
To check your warehouse name, run in a Snowflake worksheet:
```sql
SHOW WAREHOUSES;
```
In our case the correct value was `COMPUTE_WH`, not the default placeholder `PROJET_SID_WH`.

#### 2. Column name mismatches in HOSPITALISATION files
The source files for `HOSPITALISATION` use different column names than the STG table:
- `ID_CONSULT_HOSPI` in the file → `ID_CONSULT` in the table
- `NO_CHAMBRE_HOSPI` in the file → `NO_CHAMBRE` in the table

This is handled automatically by the script via a `column_renames` mapping before insertion.

#### 3. Idempotency warning
- **Full tables** (CHAMBRE, PERSONNEL, MEDICAMENT): safe to rerun, the table is truncated before each insert.
- **Delta tables** (PATIENT, CONSULTATION, TRAITEMENT, HOSPITALISATION): rerunning will insert duplicates. Before a full reload, manually truncate these tables in Snowflake:
```sql
TRUNCATE TABLE STG.PUBLIC.PATIENT;
TRUNCATE TABLE STG.PUBLIC.CONSULTATION;
TRUNCATE TABLE STG.PUBLIC.TRAITEMENT;
TRUNCATE TABLE STG.PUBLIC.HOSPITALISATION;
```

### Running the script
```bash
python ingest_stg.py
cat logs/ingest_stg.log
```

### Expected behavior
All 7 tables across all 12 daily folders should load with no errors.
Actions are logged in `logs/ingest_stg.log`.

## Lot 2.3 - Data Warehouse Loading (Part 1)
This phase transforms loaded data and populates the data warehouse tables.

### Objectives
- Implement execution tracking macros for each process.
- Run start and end actions inside each model.
- Develop SQL models to populate `WRK` and `SOC` tables.

### Target tables
- `ROOM`
- `PARTY`
- `MEDICINE`

### Best practices
- Use clear and well-documented scripts.
- Prefer reproducible and easy-to-repeat processes.
- Handle errors and record execution history.
