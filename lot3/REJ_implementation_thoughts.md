# Architecture Reflections: The `REJ` Database and Data Quarantine

## 1. Initial Goal: Implementing a Strict Data Quarantine (REJ Layer)
In the initial architecture design (Lot 1 & Lot 2), we provisioned a `REJ` (Rejets) database and specifically designed the `REJ.PUBLIC.T_REJET` table. The primary objective was to implement a strict data quarantine mechanism: whenever data anomalies (e.g., duplicated business keys, missing mandatory fields) were detected during the staging (`STG`) to working (`WRK`) phase, the pipeline should not only flag the error but also physically isolate and archive the offending rows into the `T_REJET` table for further investigation.

We attempted to implement this automated rejection by enhancing the dbt `check_duplicates` macro. The conceptual design was elegant: using Snowflake's `OBJECT_CONSTRUCT(*)` function to convert the entire conflicting row into a JSON `VARIANT` and inserting it into the `REJ` table automatically upon test failure.

## 2. Technical Challenges and the "Execution Timing Paradox"
While the conceptual design was solid, we encountered significant architectural hurdles when trying to physically implement it within the dbt paradigm during Lot 3:

*   **The Post-Hook Paradox:** dbt tests and macros (like our duplicate checker) inherently run *after* the data has been transformed and loaded into the target table (e.g., the `SOC` layer). This means that by the time we detect a duplicate and copy it to the `REJ` table, the dirty data has already contaminated the target business table.
*   **Intrusive Pipeline Refactoring:** To achieve true "pre-routing" (stopping dirty data *before* it enters the target table), we would have to fundamentally rewrite the SQL logic of every single `WRK` and `SOC` model. We would need to introduce complex `LEFT JOIN` exclusions, `WHERE NOT EXISTS` clauses, or intricate `MERGE` statements across the entire project. This shifts the complexity from a centralized macro to every individual model, violating the DRY (Don't Repeat Yourself) principle and significantly increasing maintenance overhead.

## 3. Rationale for Deprecation: Trade-offs and Project Scope
Considering the project was advancing towards Lot 4 (Data Visualization in PowerBI), a critical risk assessment led to the decision to suspend the physical implementation of the `REJ` routing:

1.  **Risk to Pipeline Stability:** Refactoring the core ELT pipeline at this late stage posed a high risk of breaking the data flow. Any instability in the `WRK` or `SOC` layers would directly impact the final PowerBI dashboards, jeopardizing the core deliverables of the project.
2.  **Sufficiency of Current Auditing (`TCH`):** Our current technical auditing framework (`TCH` database, utilizing `T_SUIVI_RUN` and `T_SUIVI_TRMT`) is already highly mature. The pipeline successfully catches errors, halts execution (`EXEC_STTS_CD = 'KO'`), and logs the exact duplicate counts. For the scope of this academic project, this explicit error-catching and pipeline-halting mechanism is sufficient to guarantee data integrity, even without physical quarantine.

## 4. The Two-Tier Defense Mechanism (Why we didn't strictly need REJ)
Upon analyzing the data flow, we realized our pipeline already implicitly handles dirty data through a robust **Two-Tier Defense Mechanism**, which mitigates the need for a complex physical `REJ` routing:

*   **Tier 1: Proactive Filtering (WRK Layer):** Inside the working (`WRK`) layer SQL models, data is actively cleansed using window functions (e.g., `QUALIFY ROW_NUMBER() OVER (...) = 1`) and deduplication logic. This pre-emptive strike effectively neutralizes the raw duplicates coming from the `STG` layer *before* they can propagate further.
*   **Tier 2: Reactive Assertion (TCH Auditing):** Our dbt macros (like `check_duplicates`) act as the ultimate safety net. If Tier 1 fails (e.g., due to a code regression), the macro detects the anomalies post-load, triggers a `KO` status in the `TCH` logging tables, and acts as a circuit breaker to halt the Airflow DAG, preventing corrupted data from reaching the PowerBI dashboards.

Because Tier 1 works so effectively, the Tier 2 macros correctly detect 0 duplicates during final tests. The dirty data is squashed gracefully during transformation.

## 5. Conclusion and Future Perspectives
The decision to abandon the active population of the `REJ` table was a conscious engineering trade-off: prioritizing pipeline stability and dashboard delivery over marginal gains in automated anomaly archiving. 

If this architecture were to be deployed in a production enterprise environment, the `REJ` implementation would be a necessary evolution. The optimal approach would likely involve migrating the routing logic upstream (e.g., implementing strict pre-validation checks during the initial Python ingestion phase before dbt takes over) rather than relying on downstream dbt macros.
