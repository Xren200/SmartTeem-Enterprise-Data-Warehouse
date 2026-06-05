# Lot 2: Data Ingestion and Data Warehouse Loading (Part 1)

## structure of the folder
lot2/
├── install_sid.py           # Orchestrateur principal
├── ingest_stg.py            # ingest data into STG tables (lot2.2)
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

### ⚠️ Notes / Known issues & fixes applied

#### 1. Column name mismatches in HOSPITALISATION files
The source files for `HOSPITALISATION` use different column names than the STG table:
- `ID_CONSULT_HOSPI` in the file → `ID_CONSULT` in the table
- `NO_CHAMBRE_HOSPI` in the file → `NO_CHAMBRE` in the table

This is handled automatically by the script via a `column_renames` mapping before insertion.

#### 2. Idempotency (Fixed / Résolu) (02 june)
- **Full tables** (CHAMBRE, PERSONNEL, MEDICAMENT): safe to rerun, the table is truncated before each insert.
- **Delta tables** (PATIENT, CONSULTATION, TRAITEMENT, HOSPITALISATION): rerunning would insert duplicates. this is not the expected behavior. We should not resinsert duplicates.



### Running the script
```bash
python ingest_stg.py
cat logs/ingest_stg.log
```

### Expected behavior
All 7 tables across all 12 daily folders should load with no errors, and running the script multiple times will not insert any duplicate data.
Actions are logged in `logs/ingest_stg.log` and tracked in `TCH.PUBLIC.LOAD_LOG`.

===============================================================================
-------------------------- last update (02 june)--------------------------------
===============================================================================


#### 3. Updates (03 june)
This section documents the crucial technical enhancements, bug fixes, and source data quality analysis completed for **Lot 2.1** and **Lot 2.2** to ensure a production-grade, highly resilient data pipeline.

##### 3.1. Robust Idempotency & Auditing Implementation (Lot 2.2)
We integrated the technical logging table `TCH.PUBLIC.LOAD_LOG` into the core Python ingestion script `ingest_stg.py`.
* **Delta Tables Idempotency:** For incremental (DELTA) tables (`PATIENT`, `CONSULTATION`, `TRAITEMENT`, `HOSPITALISATION`), the script now performs a metadata query before loading any daily file. If a successful load is already logged in `TCH.PUBLIC.LOAD_LOG` with `STATUS = 'SUCCESS'` for that specific filename, the file is safely skipped. This guarantees **absolute idempotency** and prevents the injection of duplicates on multiple script runs.
* **Full Tables Ingestion:** For FULL tables (`CHAMBRE`, `PERSONNEL`, `MEDICAMENT`), the script truncates the target table before reloading to ensure the data is perfectly fresh and does not accumulate duplicates.
* **Execution Audit Logging:** Each ingestion run generates a unique `LOAD_ID` (UUIDv4) and records key execution metadata: `STARTED_AT`, `ENDED_AT`, `STATUS` (`STARTED` / `SUCCESS` / `FAILED`), `ROWS_PROCESSED`, and detailed error messages in case of failures.

##### 3.2. Path Portability & Directory Resolution Fixes
We resolved working directory bugs in both `install_sid.py` and `ingest_stg.py` by refactoring relative paths into dynamic absolute paths using Python's `__file__` system. 
* **Impact:** The scripts can now be run seamlessly from **any working directory** (whether executed from the repository root `python lot2/install_sid.py` or from within the subfolder `cd lot2 && python install_sid.py`) without raising file-not-found exceptions for SQL schemas or raw text data.

### 3.3. UTF-8 BOM SQL Compilation Fixes (Encoding)
We identified and fixed a critical SQL compilation error (`unexpected '-'`) encountered in Snowflake when executing the schema scripts `TCH_tables.sql` and `SOC_tables.sql`.
* **Root Cause:** The SQL scripts generated on certain editors contained a hidden UTF-8 Byte Order Mark (BOM) at the beginning.
* **Fix:** Upgraded the file reader in `install_sid.py` to open SQL schemas with `encoding='utf-8-sig'`, which automatically strips the BOM before transmitting queries to Snowflake.



## Notes for lot 2.2:
### 🚨 Critical Source Data Quality Discovery (Raw Duplicates Anomaly)
During verification of `STG.PUBLIC.PATIENT`, a discrepancy was identified between the total physical row count and the unique patient counts:
* **Total Physical Rows:** `13,928`
* **Distinct Patient IDs (`ID_PATIENT`):** `12,313`
* **Distinct Patient-Update combinations (`ID_PATIENT` + `TS_MAJ_PATIENT`):** `12,313`

#### Technical Diagnosis:
Through database querying and trace analysis, we confirmed that **exactly 1,510 patient update records are present as duplicate lines within the daily raw source `.txt` files** (i.e. identical patient IDs with the exact same updated timestamps were exported multiple times from the source hospital system).

#### Architectural Strategy:
1. **Preservation in STG:** In line with data warehousing best practices, the Staging Layer (`STG`)'s core mission is to preserve the exact raw, untouched state of the source files. Therefore, our ingestion script correctly loads these raw duplicate rows.
2. **Resolution in SOC (Lot 2.3):** These 1,510 duplicate records will be filtered, deduplicated, and resolved into Slowly Changing Dimensions (SCD Type 2) during the **Core Warehouse Layer (SOC)** transformation stage in **Lot 2.3**, utilizing SQL window functions (`ROW_NUMBER() OVER (PARTITION BY ID_PATIENT ORDER BY TS_MAJ_PATIENT DESC)`) or `DISTINCT` modifiers.


===============================================================================
-------------------------------- last update: 03 june-----------------------------
===============================================================================












## Lot 2.3 - Data Warehouse Loading (Part 1)
This phase transforms loaded data and populates the data warehouse tables using dbt.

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

--- 

### Execution-Tracking Macros

#### Prerequisites — re-execute `install_sid.py`

`TCH.PUBLIC.EXECUTION_LOG` was originally created with 6 columns. The tracking macros need 5 additional columns:

| New column | Type | Purpose |
|---|---|---|
| `MATERIALIZATION_TYPE` | VARCHAR(20) | `'full'` or `'delta'` — type of perimeter for the executed operation (is it a full rebuild overwriting the given table or an update applied to certain rows ?) drives the `ROWS_ADDED` formula |
| `ROW_COUNT_BEFORE` | INTEGER | Rows in the target table **before** the model ran |
| `ROW_COUNT_AFTER` | INTEGER | Rows in the target table **after** the model ran |
| `ROWS_ADDED` | INTEGER | See formula below |
| `DUPLICATE_COUNT` | INTEGER | Null when clean; set when duplicates (same primary keys) are found |

`lot2/sql/TCH_tables.sql` has been updated with both the new `CREATE TABLE` definition (for brand-new environments) **and** `ALTER TABLE … ADD COLUMN IF NOT EXISTS` statements (for existing environments). Re-running `install_sid.py` executes this file and applies all changes safely:

```powershell
# From the project root, with .venv active (python -m venv .venv)
python lot2\install_sid.py
```

> The `IF NOT EXISTS` guard makes every `ALTER` idempotent — running it on an already-migrated table is harmless.

---

#### Step-by-step reasoning behind each macro

##### `log_execution_start` — pre-hook

**File:** `dbt/macros/log_execution_start.sql`  
**Fires:** Before each model materializes (global hook on `2_wrk`, `3_tch`, `4_soc` layers).

**Step-by-step reasoning:**

1. **Read operation perimeter** (`(config.get('meta') or {}).get('operation_perimeter', 'full')`): reads `operation_perimeter` from `config.meta`, declared via `+meta: {operation_perimeter: full}` in `dbt_project.yml`. `meta` is the dbt-sanctioned home for custom config keys — top-level custom keys trigger a deprecation warning in dbt 1.x.

2. **Check whether the target table already exists** (`adapter.get_relation(...)`): on the very first `dbt run`, the target table does not exist yet. Without this guard, `SELECT COUNT(*) FROM SOC.PUBLIC.R_ROOM` would throw a "table not found" error and abort. If the relation is absent, `ROW_COUNT_BEFORE = 0`.

3. **Count rows before** (`run_query("SELECT COUNT(*) FROM " ~ this)`): captures the state of the table *before* dbt touches it. For a full operation, this is the row count of the old version about to be replaced.

4. **Guard with `{% if execute %}`**: dbt parses all macros twice — once to compile, once to execute. `run_query()` must only run during execution, not parse time. Without this guard, `dbt compile` would crash.

5. **Insert a `STARTED` row** keyed by `(invocation_id, model_name)`: `invocation_id` is a UUID dbt generates once per `dbt run` command, shared across all models in that run. Combined with `model_name`, the pair uniquely identifies this model's execution. The post-hook macros `UPDATE` this exact row — no orphan rows, single source of truth.

6. **Print `[START]` to the terminal**: a `{% do log(...) %}` call prints `[START] <model> | type=<mat_type> | rows_before=<N>` before the model SQL executes, for immediate visibility during `dbt run`.

---

##### `log_execution_end` — post-hook #1

**File:** `dbt/macros/log_execution_end.sql`  
**Fires:** After the model materializes, before `check_duplicates`.

**Step-by-step reasoning:**

1. **Count rows after** (`run_query("SELECT COUNT(*) FROM " ~ this)`): the target table now exists and is fully built. No `adapter.get_relation` guard needed here.

2. **UPDATE, not INSERT**: the pre-hook already wrote the row. Updating it avoids orphan rows and keeps one record per model execution.

3. **Read `ROW_COUNT_BEFORE` and compute `ROWS_ADDED` in Jinja**: a SELECT fetches `ROW_COUNT_BEFORE` from the row already written by the pre-hook, then `ROWS_ADDED` is computed before any SQL is sent:

   | Operation type | `ROWS_ADDED` formula | Meaning |
   |---|---|---|
   | `full` | `ROW_COUNT_AFTER` | Total rows loaded in the full rebuild |
   | `delta` | `ROW_COUNT_AFTER − ROW_COUNT_BEFORE` | Net new rows appended |

   The UPDATE then uses `{{ rows_added }}` directly — no SQL CASE expression needed.

4. **Print `[END]` to the terminal**: prints `[END] <model> | type=<mat_type> | rows_after=<M> | rows_added=<K>` before the UPDATE executes.

5. **Implicit failure signal**: if the model itself fails, dbt does not run post-hooks. The `STARTED` row written by `log_execution_start` will never be updated. A row stuck at `STATUS = 'STARTED'` with no `ENDED_AT` is an unambiguous failure marker.

---

##### `check_duplicates` — post-hook #2 (per-model)

**File:** `dbt/macros/check_duplicates.sql`  
**Fires:** After `log_execution_end`, configured per model via `{{ config(post_hook=[...]) }}`.

**Step-by-step reasoning:**

1. **Takes `key_column` as argument**: the primary key differs per model (`ROOM_NUM` for `r_room`, `ID_PATIENT` for a future patient model, etc.). A global hook cannot know this — it must be declared per model.

2. **Runs a `GROUP BY … HAVING COUNT(*) > 1` subquery**: counts groups that appear more than once. This is the canonical SQL duplicate detection pattern. The outer `COUNT(*)` returns the number of distinct duplicate key values (not the total number of duplicate rows).

3. **Two outcomes**:
   - **Duplicates found**: emits `[WARNING]` to the dbt console (visible in `dbt run` output) and overwrites `STATUS = 'WARNING'` + sets `DUPLICATE_COUNT` in `EXECUTION_LOG`.
   - **Clean**: emits `[OK]` to the console; `EXECUTION_LOG` is left at `STATUS = 'SUCCESS'`.

4. **Must run after `log_execution_end`**: if the order were reversed, `log_execution_end` would overwrite `STATUS = 'WARNING'` back to `'SUCCESS'`. Running second, the warning correctly overrides success.

5. **`{% if execute %}` guard**: same reason as in `log_execution_start` — `run_query()` must not execute at parse time.

---

#### Full hook execution order for `r_room`

```
dbt run --select 4_soc.r_room
│
├── PRE-HOOK:    log_execution_start()
│   ├── INSERT INTO EXECUTION_LOG (STATUS='STARTED', ROW_COUNT_BEFORE=N)
│   └── log "[START] r_room | type=full | rows_before=N"
│
├── MODEL SQL:   CREATE OR REPLACE TABLE SOC.PUBLIC.R_ROOM AS (...)
│
├── POST-HOOK 1: log_execution_end()
│   ├── log "[END]   r_room | type=full | rows_after=M | rows_added=M"
│   └── UPDATE EXECUTION_LOG SET STATUS='SUCCESS', ROW_COUNT_AFTER=M, ROWS_ADDED=M
│
└── POST-HOOK 2: check_duplicates('ROOM_NUM')
    ├── Clean  → log "[OK]"  — EXECUTION_LOG unchanged
    └── Dirty  → log "[WARNING]", UPDATE STATUS='WARNING', DUPLICATE_COUNT=K
```

---

#### Testing guide — exact PowerShell commands

All commands assume you are at the **project root** (`SMART_TEEM/`) with the venv active.

##### Environment setup

```powershell
# Activate the virtual environment
.venv\Scripts\Activate.ps1

# Load credentials from .env
Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
        [System.Environment]::SetEnvironmentVariable($Matches[1].Trim(), $Matches[2].Trim(), 'Process')
    }
}

# Move into the dbt project and point to the local profiles.yml
cd dbt
$env:DBT_PROFILES_DIR = "."
```

##### Test 1 — Compile (no database connection required)

Validates Jinja syntax and macro resolution without touching Snowflake.

```powershell
dbt compile --select 4_soc.r_room
```

Expected: `Found 1 model, 7 sources, 540 macros` — no errors.  
Inspect the compiled model SQL (hooks are not shown by compile, only the SELECT):

```powershell
Get-Content target\compiled\smart_teem_dbt\models\4_soc\r_room.sql
```

##### Test 2 — Normal run 

```powershell
dbt run --select 4_soc.r_room
```

Expected console output:
```
[START] r_room | type=full | rows_before=787
[END]   r_room | type=full | rows_after=787 | rows_added=787
[OK] No duplicates on ROOM_NUM in r_room
1 of 1 OK created sql table model PUBLIC.r_room [SUCCESS 787 in ~5s]
```

Then verify the audit row in Snowflake Snowsight (Projects -> Workspaces -> + Add New -> SQL file):
```sql
SELECT
    MODEL_NAME,
    MATERIALIZATION_TYPE,
    ROW_COUNT_BEFORE,
    ROW_COUNT_AFTER,
    ROWS_ADDED,
    DUPLICATE_COUNT,
    STATUS,
    STARTED_AT,
    ENDED_AT
FROM TCH.PUBLIC.EXECUTION_LOG
ORDER BY STARTED_AT DESC
LIMIT 5;
```

Expected: one row with `STATUS='SUCCESS'`, `MATERIALIZATION_TYPE='full'`, `ROW_COUNT_AFTER=787`, `ROWS_ADDED=787`, `DUPLICATE_COUNT=NULL`.

##### Test 3 — Duplicate warning

Insert a duplicate room in STG, then re-run:

```sql
-- Run this in Snowflake Snowsight
INSERT INTO STG.PUBLIC.CHAMBRE
SELECT * FROM STG.PUBLIC.CHAMBRE
LIMIT 1;
```

```powershell
dbt run --select 4_soc.r_room
```

Expected console output:
```
[START] r_room | type=full | rows_before=787
[END]   r_room | type=full | rows_after=788 | rows_added=788
[WARNING] 1 duplicate(s) on ROOM_NUM in r_room
1 of 1 OK created sql table model PUBLIC.r_room [SUCCESS 788 in ~5s]
```

Expected in `EXECUTION_LOG`: `STATUS='WARNING'`, `DUPLICATE_COUNT=1`.

Clean up after the test:

```sql
-- Restore the STG table to its original state (full reload)
TRUNCATE TABLE STG.PUBLIC.CHAMBRE;
-- Then re-run ingest_stg.py or re-insert from source
```

##### Test 4 — First-run safety (table does not exist yet)

Verifies that `log_execution_start` handles a missing target table **without crashing**. Without the `adapter.get_relation` guard, the pre-hook would attempt `SELECT COUNT(*) FROM SOC.PUBLIC.R_ROOM` on a non-existent table and Snowflake would throw a "table not found" error, aborting the run. The expected outcome of this test is **success** — the guard detects the absent relation, skips the COUNT, defaults `ROW_COUNT_BEFORE = 0`, and lets the model build normally.

```sql
-- Run in Snowflake Snowsight
DROP TABLE IF EXISTS SOC.PUBLIC.R_ROOM;
```

```powershell
dbt run --select 4_soc.r_room
```

Expected: run succeeds, `EXECUTION_LOG` shows `ROW_COUNT_BEFORE=0` (table was absent).

##### Test 5 — Failure detection

Temporarily break the model SQL, run, then restore.

```powershell
# 1. Introduce a syntax error in r_room.sql
#    (e.g. add "INVALID_KEYWORD" on line 1 of the SELECT)
#    Then run:
dbt run --select 4_soc.r_room
```

Expected: `ERROR` in the dbt output. Then in Snowflake:

```sql
SELECT STATUS, ENDED_AT
FROM TCH.PUBLIC.EXECUTION_LOG
ORDER BY STARTED_AT DESC
LIMIT 1;
```

Expected: `STATUS='STARTED'`, `ENDED_AT=NULL` — post-hooks never ran, failure is visible.

Restore the model and re-run to confirm recovery.

