# Lot 3: Airflow Orchestration

This phase orchestrates the full data pipeline using Apache Airflow.
Two DAGs are already included in this repository under `lot3/dags/`.

---

## What's in this folder

```
lot3/
├── dags/
│   ├── dag_install_sid.py   # DAG 1: SID installation + pipeline trigger
│   └── dag_pipeline.py      # DAG 2: Daily ingestion + dbt transformation
└── lot3.md
```

---

## DAGs Overview

### DAG 1 — `smart_teem_install`
- **Schedule**: Manual trigger only
- Run this once at deployment
- Checks if all required Snowflake databases exist (STG, WRK, SOC, TCH, REJ)
- If missing → runs `install_sid.py` to create them
- If already exist → skips installation
- Either way → automatically triggers DAG 2

```
check_databases
    ├── install_sid    (databases missing)
    └── skip_install   (databases already exist)
              ↓
        trigger_pipeline  →  DAG 2
```

### DAG 2 — `smart_teem_pipeline`
- **Schedule**: `@daily`
- Step 1: `ingest_stg` → loads .txt source files into STG tables
- Step 2: `dbt_run` → transforms STG → WRK → SOC via dbt

```
ingest_stg  →  dbt_run
```

---

## Prerequisites

### 1. Lot 2 must be set up first
Before running Lot 3, make sure Lot 2 is fully configured:
- `lot2/venv` exists with all dependencies installed
- `lot2/.env` exists with your Snowflake credentials

If not done yet, follow the instructions in `lot2/lot2.md`.

### 2. Windows users: WSL is required
Airflow does not run on Windows. All Windows users must use WSL (Windows Subsystem for Linux).
Open a WSL terminal and work from there for all commands below.

### 3. Mac / Linux users
Use your regular terminal — no additional setup needed.

---

## Installation

### ⚠️ Important: Airflow must be in its own virtual environment
Do NOT install Airflow inside `lot2/venv` — it will break dbt and snowflake dependencies.
Create a dedicated environment inside `lot3/`:

```bash
cd lot3
python3 -m venv venv-airflow
source venv-airflow/bin/activate

export AIRFLOW_HOME=$(pwd)/airflow

pip install "apache-airflow==2.9.0" --constraint \
  "https://raw.githubusercontent.com/apache/airflow/constraints-2.9.0/constraints-3.12.txt"
```

### Initialize Airflow (once per machine)

```bash
airflow db init

airflow users create \
    --username admin \
    --password admin \
    --firstname Admin \
    --lastname User \
    --role Admin \
    --email admin@example.com

mkdir -p $AIRFLOW_HOME/dags
```

### Point Airflow to the DAGs

```bash
cp dags/dag_install_sid.py $AIRFLOW_HOME/dags/
cp dags/dag_pipeline.py $AIRFLOW_HOME/dags/
```

---

## Configuration

The DAGs automatically detect the project root from their own file path.
If this fails, set it manually before starting Airflow:

```bash
export SMART_TEEM_PROJECT_ROOT=/your/path/to/projet-smart-teem
```

---

## Starting Airflow

Run this every time you want to use the pipeline:

```bash
cd lot3
source venv-airflow/bin/activate
export AIRFLOW_HOME=$(pwd)/airflow
export SMART_TEEM_PROJECT_ROOT=/your/path/to/projet-smart-teem
airflow standalone
```

Open **http://localhost:8080** — login: `admin` / `admin`

---

## Running the Pipeline

1. **Unpause both DAGs** using the toggle switch in the UI
2. **Trigger `smart_teem_install`** manually with the ▶️ button
3. DAG 1 checks Snowflake → installs if needed → triggers DAG 2 automatically
4. DAG 2 loads STG then runs dbt

---

## ⚠️ Known Issues

### DAG 2 must be unpaused before triggering DAG 1
If `smart_teem_pipeline` is paused, the trigger at the end of DAG 1 will not work.
Always unpause both DAGs first.

### Warehouse name
Verify your Snowflake warehouse name — it must match what is in your `.env`.
Check available warehouses with:
```sql
SHOW WAREHOUSES;
```

### lot2/venv may need repairs if Airflow was accidentally installed there
If dbt stops working after installing Airflow, repair `lot2/venv` with:
```bash
cd lot2 && source venv/bin/activate
pip install "cryptography>=46.0.5" "protobuf<7.0,>=6.0" "click>=8.3.0" \
            "sqlparse>=0.5.5" "jinja2>=3.1.6" "typing_extensions>=4.14.1" \
            "certifi>=2024.7.4" "idna>=3.7" "pyjwt>=2.10.1" \
            "requests>=2.32.4" --upgrade
```

---

## Recent Updates (06/14)

To ensure the pipeline runs reliably and matches the project delivery requirements, the following fixes were applied:

* **Folder Structure**: Moved the `dbt` project into `lot3/dbt` to match Lot 3 requirements. Collected all database creation statements into a single script (`lot2/sql/00_create_databases.sql`).
* **Environment Variables**: Fixed the Airflow DAGs (`dag_pipeline.py`, `dag_install_sid.py`) to load `.env` variables using `source` instead of `grep | xargs`. This resolves the missing `SNOWFLAKE_ACCOUNT` error during dbt execution.
* **Data Deduplication**: Added `SELECT DISTINCT` to WRK layer models and SOC layer joins (e.g., `o_cons`). This prevents the `42P18: Duplicate row detected` database error when dbt performs incremental merges in Snowflake.
* **Repository Cleanup**: Removed compiled dbt artifacts (`dbt/target/`), Python cache files, and Airflow SQLite logs from Git tracking to keep the repository clean.
