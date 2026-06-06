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
- Record execution history — rows, status, duplicates, failures — in `TCH.PUBLIC.EXECUTION_LOG`.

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

**TCH is a parallel technical layer**, not a stage in STG→WRK→SOC. The base log tables (`SID_INSTALLATION_LOG`, `EXECUTION_LOG`, `LOAD_LOG`) are created once by `install_sid.py` and written only by the macros below — they are **never** dbt models. Any model placed in `3_tch` is a *derived* summary (recomputable from the logs), so a `table` materialization there wipes nothing irreplaceable and is fine.

### Cleaning & deduplication (WRK)
Per the Lot 2.2 data-quality discovery (1,510 duplicate raw patient rows), duplicates are resolved in the **WRK** (silver) layer, not in SOC. The canonical pattern keeps the most recent row per business key:
```sql
qualify row_number() over (partition by ID_PATIENT order by TS_MAJ_PATIENT desc) = 1
```
SOC then trusts its WRK input. `check_duplicates` on a SOC model is therefore a **last-line assertion** that should never fire in normal operation.

---

### Execution-Tracking Macros

#### `TCH.PUBLIC.EXECUTION_LOG` — schema

The tracking macros require five columns in addition to the original six. They are added by `lot2/sql/TCH_tables.sql`, which contains **both** the full `CREATE TABLE IF NOT EXISTS` (fresh environments) **and** idempotent `ALTER TABLE … ADD COLUMN IF NOT EXISTS` migrations (already-deployed environments):

| Column | Type | Purpose |
|---|---|---|
| `MATERIALIZATION_TYPE` | VARCHAR(20) | the **dbt materialization** (`view` / `table` / `incremental`), read from `config.get('materialized')`. Drives the `ROWS_ADDED` formula. |
| `ROW_COUNT_BEFORE` | INTEGER | rows in the target **before** the model ran (informational) |
| `ROW_COUNT_AFTER` | INTEGER | rows in the target **after** the model ran |
| `ROWS_ADDED` | INTEGER | see formula below |
| `DUPLICATE_COUNT` | INTEGER | NULL when clean; set when duplicate keys are found |

Re-run the installer once to apply the migration (the `IF NOT EXISTS` guards make it safe to repeat, and it never recreates the table):
```powershell
python lot2\install_sid.py
```
---

#### `log_execution_start` — pre-hook
**File:** `dbt/macros/log_execution_start.sql`
**Fires:** before every model carrying the audit hooks (`2_wrk`, `3_tch`, `4_soc`).

1. **Read the materialization** — `config.get('materialized', 'table')` — and record it in `MATERIALIZATION_TYPE`. The `'table'` argument is only a never-reached fallback (dbt always resolves a materialization).
2. **Existence guard** — `adapter.get_relation(...)`. On the first run (or after a manual `DROP`) the target may not exist; the guard skips the `COUNT(*)` and sets `ROW_COUNT_BEFORE = 0` instead of crashing.
3. **Count rows before** (informational only — `ROWS_ADDED` is derived in the post-hook).
4. **`{% if execute %}` guard** so `run_query()` does not run at parse time (`dbt compile` would otherwise crash).
5. **INSERT a `STARTED` row** keyed by `(invocation_id, model_name)`. `invocation_id` is the UUID dbt generates once per `dbt run`; the post-hook UPDATEs this exact row.
6. **Print `[START]`** to the terminal: `[START] <model> | mat=<materialization> | rows_before=<N>`.

#### `log_execution_end` — post-hook #1
**File:** `dbt/macros/log_execution_end.sql`
**Fires:** after the model materializes, before `check_duplicates`.

1. **Count rows after** (the table now exists and is built).
2. **Compute `ROWS_ADDED` in Jinja**, branching on the materialization:

   | Materialization | `ROWS_ADDED` formula | Meaning |
   |---|---|---|
   | `incremental` | `ROW_COUNT_AFTER − ROW_COUNT_BEFORE` | net new rows this run |
   | `table` / `view` | `ROW_COUNT_AFTER` | total rows in the full rebuild |

3. **Caveat (merge):** for an incremental **merge** model, `AFTER − BEFORE` counts only *net* inserts and **misses updated rows** (an update does not change the row count). For an **append** model it is exact. The fully robust alternative is `COUNT(*) WHERE EXEC_ID = invocation_id`, which also captures merge-updates because the merge re-stamps them with the current run's id — adopt it if counting updates matters.
4. **UPDATE** the `STARTED` row → `STATUS='SUCCESS'`, `ROW_COUNT_AFTER`, `ROWS_ADDED`.
5. **Print `[END]`**: `[END] <model> | mat=<materialization> | rows_after=<M> | rows_added=<K>`.

#### `check_duplicates` — post-hook #2 (per model)
**File:** `dbt/macros/check_duplicates.sql`
**Fires:** after `log_execution_end`, configured per model via `{{ config(post_hook=[...]) }}`.

1. Takes `key_column` as an argument (the PK differs per model — `ROOM_NUM`, `MEDC_ID`, …), so it cannot be a global hook.
2. Runs `GROUP BY key_column HAVING COUNT(*) > 1`; the outer `COUNT(*)` returns the number of duplicate **key values**.
3. **Duplicates found** → `[WARNING]` to the console, overwrite `STATUS='WARNING'` and set `DUPLICATE_COUNT`. **Clean** → `[OK]`, log unchanged.
4. **Must run after `log_execution_end`** so its `WARNING` overrides the `SUCCESS` written first (post-hook ordering: project-level hooks run before model-level hooks). This ordering dependency is a known fragility — kept for simplicity; the alternative is to compute the status once inside `log_execution_end`.
5. `{% if execute %}` guard (same reason as above).

#### `finalize_audit` — on-run-end (failure capture)
**File:** `dbt/macros/finalize_audit.sql`
**Fires:** once, after all models, via `on-run-end: ["{{ finalize_audit() }}"]` in `dbt_project.yml`.

When a model fails, dbt does not run its post-hooks, so its `EXECUTION_LOG` row stays at `STATUS='STARTED'`. `finalize_audit` sweeps the log at the end of the run and sets any row still `STARTED` to `STATUS='FAILED'` with an `ENDED_AT`. This converts a failure from an *implicit* signal (a stuck `STARTED`) into an *explicit* `FAILED`.

> Scope: `finalize_audit` should filter on the current `invocation_id` so a concurrent run's in-flight rows are never touched. With `threads: 1` and no parallel runs this is moot, but keep it in mind if you scale up.

---

#### Full hook execution order for `r_room` (incremental, full source via merge)
```
dbt run --select 4_soc.r_room
│
├── PRE-HOOK:    log_execution_start()
│   ├── INSERT EXECUTION_LOG (STATUS='STARTED', MATERIALIZATION_TYPE='incremental', ROW_COUNT_BEFORE=N)
│   └── log "[START] r_room | mat=incremental | rows_before=N"
│
├── MODEL SQL:   MERGE INTO SOC.PUBLIC.R_ROOM USING (deduped source) ON ROOM_NUM …
│                (upsert — the install-created table and its PK are preserved)
│
├── POST-HOOK 1: log_execution_end()
│   ├── log "[END]   r_room | mat=incremental | rows_after=M | rows_added=M-N"
│   └── UPDATE EXECUTION_LOG SET STATUS='SUCCESS', ROW_COUNT_AFTER=M, ROWS_ADDED=M-N
│
├── POST-HOOK 2: check_duplicates('ROOM_NUM')
│   ├── Clean → log "[OK]"  — EXECUTION_LOG unchanged
│   └── Dirty → log "[WARNING]", UPDATE STATUS='WARNING', DUPLICATE_COUNT=K
│
└── ON-RUN-END:  finalize_audit()  → any row still 'STARTED' (failed model) → 'FAILED'
```

---

#### Testing guide — PowerShell

All commands assume the **project root** (`SMART_TEEM/`) with the venv active.

##### Environment setup
```powershell
.venv\Scripts\Activate.ps1

# Load credentials from .env
Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
        [System.Environment]::SetEnvironmentVariable($Matches[1].Trim(), $Matches[2].Trim(), 'Process')
    }
}

cd dbt
$env:DBT_PROFILES_DIR = "."
```

##### Test 1 — Compile (no DB connection)
```powershell
dbt compile --select 4_soc.r_room
```
Validates Jinja and macro resolution. Expected: model found, no errors.

##### Test 2 — Normal run
```powershell
dbt run --select 4_soc.r_room
```
**First load** into the empty install-created table:
```
[START] r_room | mat=incremental | rows_before=0
[END]   r_room | mat=incremental | rows_after=787 | rows_added=787
[OK] No duplicates on ROOM_NUM in r_room
```
**A second identical run** (full source unchanged) — the merge matches every key, nothing new is inserted:
```
[START] r_room | mat=incremental | rows_before=787
[END]   r_room | mat=incremental | rows_after=787 | rows_added=0
[OK] No duplicates on ROOM_NUM in r_room
```
Verify the audit row in Snowsight:
```sql
SELECT MODEL_NAME, MATERIALIZATION_TYPE, ROW_COUNT_BEFORE, ROW_COUNT_AFTER,
       ROWS_ADDED, DUPLICATE_COUNT, STATUS, STARTED_AT, ENDED_AT
FROM TCH.PUBLIC.EXECUTION_LOG
ORDER BY STARTED_AT DESC
LIMIT 5;
```
Expected: `STATUS='SUCCESS'`, `MATERIALIZATION_TYPE='incremental'`, `DUPLICATE_COUNT=NULL`.

##### Test 3 — Dedup verification
Insert a duplicate room into STG, then re-run:
```sql
INSERT INTO STG.PUBLIC.CHAMBRE SELECT * FROM STG.PUBLIC.CHAMBRE LIMIT 1;
```
```powershell
dbt run --select 4_soc.r_room
```
Because the model deduplicates its input before the merge, the duplicate `ROOM_NUM` is collapsed and SOC stays clean — expect `[OK]` and `DUPLICATE_COUNT=NULL`. `check_duplicates` firing `[WARNING]` would mean a dedup gap in the model. Clean up:
```sql
TRUNCATE TABLE STG.PUBLIC.CHAMBRE;  -- then re-run ingest_stg.py
```

##### Test 4 — First-run safety (target absent)
Verifies that `log_execution_start` handles a missing target without crashing (the `adapter.get_relation` guard skips the `COUNT(*)` and defaults `ROW_COUNT_BEFORE=0`).
```sql
DROP TABLE IF EXISTS SOC.PUBLIC.R_ROOM;
```
```powershell
dbt run --select 4_soc.r_room
```
Expected: run succeeds, `ROW_COUNT_BEFORE=0`. (dbt rebuilds the relation on this run; re-run `install_sid.py` afterwards if you want the install-defined PK back.)

##### Test 5 — Failure detection (now explicit)
Introduce a syntax error in `r_room.sql`, then run:
```powershell
# 1. Introduce a syntax error in r_room.sql
#    (e.g. add "INVALID_KEYWORD" on line 1 of the SELECT)
#    Then run:
dbt run --select 4_soc.r_room
```
Expected: `ERROR` in dbt output. Then in Snowsight:
```sql
SELECT STATUS, STARTED_AT, ENDED_AT
FROM TCH.PUBLIC.EXECUTION_LOG
ORDER BY STARTED_AT DESC
LIMIT 1;
```
Expected: **`STATUS='FAILED'`** with `ENDED_AT` set — `log_execution_end` never ran, so the row was left `STARTED`, and `finalize_audit` (on-run-end) flipped it to `FAILED`. Restore the model and re-run to confirm recovery.
===============================================================================
-------------------------------- last update: 05 june-----------------------------
===============================================================================
