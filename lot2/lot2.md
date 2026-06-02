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
This phase loads source files into STG tables.
note: we may have to create a sperate folder for this step 

### Objectives
- Develop scripts to populate staging tables (`STG`).
- Load text files into RAW tables in Snowflake.

### Key points
- Scripts should be robust and able to recover data correctly.
- Raw data should be stored in `STG` before transformation.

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
