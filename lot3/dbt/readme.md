# WRK and SOC dbt Models

## Overview

This part of the project implements the dbt models used to populate the WRK and SOC layers of the Snowflake data warehouse.

The objective is to transform the data previously loaded into the STG database by `ingest_stg.py`, and then prepare clean and structured tables for the SOC layer.

The general workflow is:

```text
Source files
    ↓
ingest_stg.py
    ↓
STG database
    ↓
dbt WRK models
    ↓
WRK database
    ↓
dbt SOC models
    ↓
SOC database
```

The WRK layer is used for the main transformation logic: column renaming, deduplication, union of several sources, and generation of technical identifiers when required by the mapping file.

The SOC layer is intended to be more stable. In most cases, SOC models select data from the corresponding WRK tables with little or no additional transformation.

---

## Code Organization

The dbt project is located in the `dbt/` folder.

The main folders used for this work are:

```text
dbt/
├── dbt_project.yml
├── profiles.yml
├── macros/
│   └── generate_schema_name.sql
└── models/
    ├── 2_wrk/
    │   ├── wrk_room.sql
    │   ├── wrk_medicine.sql
    │   └── wrk_party.sql
    └── 4_soc/
        ├── r_room.sql
        ├── r_medc.sql
        └── r_part.sql
```

---

## WRK Models

The WRK models are materialized as tables in the `WRK.PUBLIC` schema.

They are responsible for the main transformation logic.

### WRK models

Three WRK models were implemented:

```text
wrk_room.sql
wrk_medicine.sql
wrk_party.sql
```

Their role is to transform STG data into cleaner intermediate WRK tables before loading the SOC layer.

- `wrk_room.sql` transforms room data from `STG.PUBLIC.CHAMBRE` into `WRK.PUBLIC.WRK_ROOM`, mainly by renaming columns according to the mapping file.
- `wrk_medicine.sql` transforms medicine data from `STG.PUBLIC.MEDICAMENT` into `WRK.PUBLIC.WRK_MEDICINE` and deduplicates records using the business key `CD_MEDICAMENT + CATG_MEDICAMENT + MARQUE_FABRI`. The persistent integer `MEDC_ID` is assigned later in `R_MEDC`.
- `wrk_party.sql` builds `WRK.PUBLIC.WRK_PARTY` by combining personnel and patient data from `STG.PUBLIC.PERSONNEL` and `STG.PUBLIC.PATIENT`. It standardizes both sources into `SRC_ID` and `SRC_TYP`; the persistent integer `PART_ID` is assigned later in `R_PART`.

Overall, the WRK layer is where the main business transformations are applied, while the SOC layer mostly reuses these prepared WRK outputs.

---

## SOC Models

The SOC models are located in:

```text
dbt/models/4_soc/
```

The implemented SOC models are:

```text
r_room.sql
r_medc.sql
r_part.sql
```

They load data from the corresponding WRK models:

```text
WRK.PUBLIC.WRK_ROOM     → SOC.PUBLIC.R_ROOM
WRK.PUBLIC.WRK_MEDICINE → SOC.PUBLIC.R_MEDC
WRK.PUBLIC.WRK_PARTY    → SOC.PUBLIC.R_PART
```

The SOC models are configured as incremental models, because the SOC tables should not be recreated at each run.

Example configuration:

```sql
{{ config(
    materialized='incremental',
    unique_key='ROOM_NUM',
    incremental_strategy='merge',
    merge_exclude_columns=['EXEC_ID', 'INSERTED_AT']
) }}
```

The `unique_key` is used by dbt to decide whether a row should be inserted or updated.

Current unique keys:

```text
R_ROOM → ROOM_NUM
R_MEDC → MEDC_ID
R_PART → PART_ID
```

The `merge_exclude_columns` option is used to avoid updating technical fields such as `EXEC_ID` and `INSERTED_AT` when an existing row is matched during a merge.

---

## dbt Configuration

The `dbt_project.yml` file configures the target database for each model layer.

The WRK models should be created in the `WRK` database:

```yaml
2_wrk:
  +database: WRK
  +schema: PUBLIC
  +materialized: table
```

The SOC models should be created in the `SOC` database:

```yaml
4_soc:
  +database: SOC
  +schema: PUBLIC
  +materialized: incremental
```

A custom schema macro is used to avoid dbt generating schemas such as `PUBLIC_PUBLIC`.

File:

```text
dbt/macros/generate_schema_name.sql
```

Purpose:

```text
If a custom schema is defined, use it directly instead of appending it to the default target schema.
```

---

## How to Run

### 1. Load environment variables

dbt reads the Snowflake connection parameters from environment variables.

From the project root in PowerShell:

```powershell
Get-Content .env | ForEach-Object {
  if ($_ -and -not $_.StartsWith('#')) {
    $parts = $_ -split '=', 2
    $key = $parts[0].Trim()
    $value = $parts[1].Trim().Trim('"').Trim("'")
    Set-Item -Path "Env:$key" -Value "$value"
  }
}
```

Then go to the dbt folder and set the profiles directory:

```powershell
cd dbt
$env:DBT_PROFILES_DIR = "$PWD"
```

### 2. Check the dbt connection

```powershell
dbt debug
```

If the connection is correct, dbt should return:

```text
Debugged All checks passed!
```

### 3. Run WRK models

Run one WRK model:

```powershell
dbt run --models 2_wrk.wrk_room
```

Run all WRK models:

```powershell
dbt run --models 2_wrk
```

### 4. Run SOC models

Run all SOC models:

```powershell
dbt run --models 4_soc
```

Run a SOC model with its upstream dependencies:

```powershell
dbt run --models +4_soc.r_room
```

The `+` ensures that the required upstream WRK model is executed before the SOC model.

---



## Execution Tracking

The TCH layer uses integer sequences defined in `lot2/sql/TCH_tables.sql`:

- `SEQ_RUN_ID` assigns `RUN_ID` values in `T_SUIV_RUN`.
- `SEQ_EXEC_ID` assigns `EXEC_ID` values in `T_SUIV_TRMT`.

At run start, `init_run_start()` creates a run with status `ENC`. Per-model
hooks create an execution with status `ENC`, update successful executions to
`OK`, and record failures or duplicate-key violations as `KO`.

SOC models call `current_treatment_id()` so their integer `EXEC_ID` references
the current `T_SUIV_TRMT` execution. No UUID or MD5 placeholder is used for
SOC execution identifiers.

---

### Airflow integration

Airflow integration is not part of this implementation.

The current dbt models can be executed manually with `dbt run`. Later, they can be connected to Airflow after `ingest_stg.py`, so the full pipeline can run automatically.


---

## Summary

This work adds the first dbt transformation models for the WRK and SOC layers.

Implemented models:

```text
WRK:
- wrk_room
- wrk_medicine
- wrk_party

SOC:
- r_room
- r_medc
- r_part
```

The WRK layer contains the main transformation logic, while the SOC layer is built as an incremental layer based on WRK outputs.

The current implementation connects SOC `EXEC_ID` values to the finalized TCH
execution-tracking mechanism.
