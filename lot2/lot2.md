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


## Lot 2.3 - Data Warehouse Loading (Part 1)
This phase transforms the staged data and populates the warehouse (`WRK` then `SOC`) using **dbt Core**, with a full execution-audit framework recorded in `TCH`.

### Objectives
- Implement execution-tracking macros that run at the **start** and **end** of every model.
- Populate `WRK` (cleaning / deduplication) and `SOC` (reference tables) with dbt models.
- Record dbt run and model execution history in `TCH.PUBLIC.T_SUIV_RUN` and
  `TCH.PUBLIC.T_SUIV_TRMT`.

### Target tables (Part 1)
| Logical name | SOC table | Source | Source perimeter |
|---|---|---|---|
| `ROOM` | `SOC.PUBLIC.R_ROOM` | `STG.CHAMBRE` | full |
| `PARTY` | `SOC.PUBLIC.R_PART` | `STG.PATIENT` (+ `STG.PERSONNEL`) | delta |
| `MEDICINE` | `SOC.PUBLIC.R_MEDC` | `STG.MEDICAMENT` | full |

### Best practices
- Clear, documented models and macros.
- Reproducible / idempotent runs.
- Errors and execution history recorded.

---

### dbt project layout
```
dbt/
├── dbt_project.yml
├── profiles.yml                   # Snowflake creds read from env vars (env_var)
├── macros/
│   ├── generate_schema_name.sql   # returns schema as-is (avoids PUBLIC_PUBLIC)
│   ├── log_execution_start.sql    # pre-hook
│   ├── log_execution_end.sql      # post-hook #1
│   ├── check_duplicates.sql       # post-hook #2 (per model)
│   └── finalize_audit.sql         # on-run-end: failure sweep
└── models/
    ├── 1_stg/   → database STG, materialized view
    ├── 2_wrk/   → database WRK, materialized table         (cleaning / dedup)
    ├── 3_tch/   → database TCH, derived audit models       (optional, parallel layer)
    └── 4_soc/   → database SOC, materialized incremental   (reference tables)
        ├── r_room.sql / r_room.yml
        ├── r_part.sql
        └── r_medc.sql
```

### Layer → database → materialization (and why)
The materialization per layer enforces the Lot 2.1 install rule **inside dbt**:

| Layer | Database | Materialization | dbt run behaviour | Install rule honoured |
|---|---|---|---|---|
| `1_stg` | STG | `view` | recomputed each run | views over the ingested tables |
| `2_wrk` | WRK | `table` | `CREATE OR REPLACE` each run | "STG and WRK tables are recreated" |
| `4_soc` | SOC | `incremental` | INSERT / MERGE into the existing table | "SOC tables are not recreated if they exist" |
| `3_tch` | TCH | `table` (derived only) | recomputed summaries over the logs | base log tables stay install-managed |

**Why SOC is `incremental`, never `table`:** a `table` materialization does `CREATE OR REPLACE`, which would recreate the SOC tables on every run — wiping data and dropping the PK / NOT NULL / DEFAULT defined by `install_sid.py`, in direct contradiction with the install rule. `incremental` writes *into* the table that `install_sid.py` created.
- **Full source → `incremental` + `merge`** on the business key (`R_ROOM` on `ROOM_NUM`, `R_MEDC` on `MEDC_ID`): upserts without recreating the table. The model **must** declare `unique_key` and must deduplicate its input (see below), otherwise the merge sees several source rows for one key.
- **Delta source → `incremental` + `append`** with an `is_incremental()` guard (`R_PART`): inserts only keys not already present.

> ⚠️ **Never run `dbt run --full-refresh` on SOC.** `--full-refresh` overrides `incremental` and performs exactly the destructive `CREATE OR REPLACE` the install rule forbids.

**TCH is a parallel technical layer**, not a stage in STG→WRK→SOC. The base
tracking tables (`SID_INSTALLATION_LOG`, `LOAD_LOG`, `T_SUIV_RUN`, and
`T_SUIV_TRMT`) are created by `install_sid.py` and written by the ingestion
process or dbt hooks. Models in `3_tch` are derived summaries, so rebuilding
them does not remove the underlying audit history.

### Cleaning & deduplication (WRK)
Per the Lot 2.2 data-quality discovery (1,510 duplicate raw patient rows), duplicates are resolved in the **WRK** (silver) layer, not in SOC. The canonical pattern keeps the most recent row per business key:
```sql
qualify row_number() over (partition by ID_PATIENT order by TS_MAJ_PATIENT desc) = 1
```
SOC then trusts its WRK input. `check_duplicates` on a SOC model is therefore a **last-line assertion** that should never fire in normal operation.

---

### Execution-Tracking Macros

The dbt pipeline records runs in `TCH.PUBLIC.T_SUIV_RUN` and model executions
in `TCH.PUBLIC.T_SUIV_TRMT`. Fresh environments create these tables and their
integer sequences through `lot2/sql/TCH_tables.sql`.

#### Runtime contract

- `SEQ_RUN_ID` generates the integer `RUN_ID` for each dbt invocation.
- `SEQ_EXEC_ID` generates the integer `EXEC_ID` for each model execution.
- `RUN_STTS_CD` and `EXEC_STTS_CD` use `ENC`, `OK`, and `KO`.
- SOC rows store the current integer `EXEC_ID` returned by
  `current_treatment_id()`.
- dbt's UUID `invocation_id` is retained only as the unique external reference
  on `T_SUIV_RUN`; it is not used as a SOC key.

#### Hook flow

1. `init_run_start` inserts one `T_SUIV_RUN` row with status `ENC`.
2. `log_execution_start` inserts one `T_SUIV_TRMT` row with status `ENC`
   before each model.
3. `log_execution_end` records row metrics and sets successful executions to
   `OK`.
4. `check_duplicates` sets the current execution to `KO` and records the
   duplicate count when a configured business key is not unique.
5. `finalize_audit` marks failed or unfinished executions as `KO`, then closes
   the run with `OK` or `KO`.

Historical rows are retained. Updates are restricted to the current run and
execution records being finalized.

#### Verification

Run a non-executing project check with:

```powershell
dbt parse --profiles-dir .
```

After an executed dbt run, inspect the audit records in Snowflake:

```sql
SELECT RUN_ID, RUN_STRT_DTTM, RUN_END_DTTM, RUN_STTS_CD, INVOCATION_ID, MESSAGE
FROM TCH.PUBLIC.T_SUIV_RUN
ORDER BY RUN_ID DESC;

SELECT RUN_ID, EXEC_ID, SCRPT_NAME, EXEC_STRT_DTTM, EXEC_END_DTTM,
       EXEC_STTS_CD, ROW_COUNT_BEFORE, ROW_COUNT_AFTER, ROWS_ADDED,
       DUPLICATE_COUNT, MESSAGE
FROM TCH.PUBLIC.T_SUIV_TRMT
ORDER BY EXEC_ID DESC;
```

Completed successful records use `OK`; failed models and duplicate-key
violations use `KO`.
