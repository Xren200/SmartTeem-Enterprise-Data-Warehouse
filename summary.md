# Pipeline Summary

## 1. Install the databases

Run:

```powershell
python lot2/install_sid.py
```

This creates the Snowflake databases and tables:

- `STG`: raw source data
- `WRK`: cleaned intermediate data
- `SOC`: final business data
- `TCH`: execution and ingestion logs
- `REJ`: rejected records

## 2. Load source files

Run:

```powershell
python lot2/ingest_stg.py
```

The files from the 12 daily folders are loaded into `STG`.

- Full tables are replaced on each run.
- Delta files are skipped if they were already loaded successfully.
- Loads are recorded in `TCH.PUBLIC.LOAD_LOG`.

## 3. Run dbt

From the `dbt` directory, load `.env` and run:

```powershell
dbt build --profiles-dir .
```

dbt processes the data through:

```text
STG -> WRK -> SOC
```

- `WRK` cleans, transforms, and removes duplicates.
- `SOC` stores the final incremental tables.
- dbt tests validate keys, mandatory values, and relationships.
- `TCH.PUBLIC.T_SUIV_RUN` and `T_SUIV_TRMT` record each dbt execution.

## Rerunning

The pipeline is idempotent:

- Already loaded delta files are not inserted twice.
- Full source tables are refreshed.
- Existing SOC identifiers remain stable.
- Repeated dbt builds do not create duplicate business records.


limit of our pipeline: 
for delta files, if an id is a duplicate, meaning a future correction/update file, it is not handled correctly. We just assume that every delta file will always have new ids/rows(consultation/traitment/hospitalisation)