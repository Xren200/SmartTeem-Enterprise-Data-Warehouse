# SMART TEEM Project

## TD 1
# TD 1 Notes - SMART_TEEM Project

## Overview

Data management and ingestion project for a centralized processing system with multiple source integration.

---

## 1. Data Sources and Interfaces

We need to handle highly heterogeneous data from files of different types, such as:
- Text files (txt)
- XML files
- JSON files
- PDF files
- Images
- etc.

### Interface Contract
For each data source/type, a contractual document must be established:
- **Source application**: Who sends the data
- **Responsibility**: Provide an interface contract exhaustively describing the transmitted data sources

---

### 2. Fundamental Data Parameters

### Scope
The system must handle two types of scope:

1. **Full perimeter (complete history)**: `full` (overwrites)
   - Reloads all data

2. **Delta (difference between two versions)**
   - Identifies incremental changes

### Normalization Format
Each source must specify:
- File naming convention
- File content
- Data types

---

### 3. What Must Be Specified in the Interface Contract During Data Ingestion

- Foreign keys
- Date corresponding to the data
  On day J, we handle the transmission of data from day J-1.

- Date and time formats (timezone is useful if the source and target applications are in different timezones)

- Transmission frequency (daily, weekly, monthly, or scheduled for a specific date)

---

## 4. APIs and Content Structures

### For APIs (sources that provide APIs)
- **Swagger/OpenAPI**: Provided by the source
- Available functions and content structures
- Extraction of required data

### Interface Contract
- **Critical document to require**
- Specifies responsibilities between parties

---

## 5. Data Ingestion and Storage

### Ingestion (`ingest`) + Staging Buffer
Annual process and replacement that collects:
- Raw data each day
- **ODS space** (Operational Data Store): Historizes data
  - Allows defining a data retention period
  - **Example**: 6 years for personal data depending on the sector
  - Archiving decision if display is limited

### Source Data Archiving
- Decision to be made if the source is accessible later
- Important to evaluate for long-term archiving

### Historization in Database or Source Server
**Option 1**: Flat files archived in a specific space
**Option 2**: Storage in a database

### Interface Validation and Control
When an interface contract is received with data:
1. **Automatic control** or **progressive verification** (row/field level)
2. Check whether:
   - The discrepancy complies with the contract
   - Decide if the file is in error
   - Or if the contract is outdated

3. **Clarity and precision**: When transmitted data = a specific version of a specific interface contract
   - Acknowledged, clear and precise at the time of transmission

---

## 6. Transformation and Cleaning Rules

### Rarity of Finalized Data Before Contract
It is rare for all source data to be finalized before the interface contract is established.
- **Field evolution**: Interface contract subject to changes

### ODS and Ingestion - Transformation Work
Raw data transformations will occur in a medallion architecture:
- Architecture: Medallion data layers
- **Source cleaning**: Restoration to proper state
- **Quality control**: Quality reports generated
  - Transmitted to the work space (business rules for this control)

### Technical Mapping (Excel or other)
Document describing the transformation rules applied:
- **Calculation**: Boolean transformations (0, 1)
- **Key creation**: Currency codes, cities transformed into entities/created keys
  - **Standardization**: Third-party entities called "part" or "party"
  - Staff/patients (individuals) standardized in the third-party repository
  - **Standardized key**: Propagated throughout the system
  - **Surrogate key**: Keys processed from existing keys

---

## 7. Mapping Examples

### Example 1: Functional Staff Table

| ID_PERS | FUNC   |
|---------|--------|
| 1       | MED    |
| 2       | INF    |

### Example 2: Patient Table

| ID_PATIENT | FUNC    |
|------------|---------|
| 1          | PATIENT |
| 2          | PATIENT |

### Example 3: Cross-reference Table

| PART | SRC_1 | SRC_2 |
|------|-------|-------|
| 1    | 1     | MED   |
| 2    | 2     | INF   |
| 3    | 1     | PAT   |
| 4    | 2     | PAT   |

### Loading Process

1. **Append**: Insert data into the target
2. **Update**:
   - Update in a target table (customer addresses stored in database)
   - Notion of confirmation (proof) if confirmed
   - Flag updated + row updated to set the flag to 1
   - Send the confirmed address

3. **Delete + Insert** (truncate + reload):
   - Empties the target table
   - Loads with source data (if data perimeter in source == full)
   - Past data history/analysis not required
   - Prevented because the city reference will no longer exist

---

## 9. Customer Address Historization Options

### Option 1: Simple Address Update (without historization)
Analyzes the address each day without a validity date.
- Issue: No history of changes
- Analysis on locations, cities (since addresses are lost)

| ID_CLI | ID_ADDR | DT_CRNT | DT_START | DT_END  |
|--------|---------|---------|----------|---------|
| 1      | 1       | 02/2024 | 02/2024  | 12/9999 |
| 1      | 2       | 01/2025 | X        | X       |

**Option 1**: Address update without validity date (addresses not historized; each time the client's address is analyzed, it distorts location/city analysis since the address is lost)

### Option 2: Historization with Validity Dates
Keep address 1 with its dates for analysis.

| ID_CLI | ID_ADDR | DT_CRNT | DT_START | DT_END  |
|--------|---------|---------|----------|---------|
| 1      | 1       | 02/2024 | 02/2024  | 12/9999 |
| 1      | 1       | 02/2024 | 02/2024  | 01/2025 |
| 1      | 2       | 01/2025 | 01/2025  | 12/9999 |

**All decisions made must be documented**

---

## 10. Technological Layers of the DATA WAREHOUSE

### Staging + Work + DATA WAREHOUSE
In parallel:
- **Technical tables TCH** (metadata and feed tracking)
- **EXEC_ID column** (created in technical tables and propagated in each row of the data warehouse)
- Scheduling to populate this row
- Start time, end time
- Data warehouse investigation (in case of issues)

### Data Warehouse Composition

#### Synthesis Layer
- Fine-grained data
- Synthesis to expose aggregated tables according to different needs

#### Staging + Work + DATA WAREHOUSE
- **Work**: Staging + Work + Technical
- **DATA WAREHOUSE created**: One day's feeds + loop

#### Airflow Mechanism
- Ingest files and populate the Staging table
- **Loop**: Load one day from staging to data warehouse for each day

### Airflow Details
- **LOT 1**: Module + Install the data warehouse
- **LOT 2**: (Snowflake: 30-day free trial regardless of storage choice) Work, Staging, Technical and DATA WAREHOUSE created
  - One day's feed + loop
  - Airflow mechanism to ingest files and populate the Staging table

- **LOT 3**: (Airflow) Populate the DATA WAREHOUSE tables
- **LOT 4**: Indicators to display (see Moodle) on PowerBI (desktop + Airflow connector / CSV export)

---

## 11. Summary of Merge and Historization Operations

### Merge
- **(update + insert)** or **delete** (reference sent in full and we want only the full state in the database)
- **Deleted** if exists in target but not in source
- **Data perimeter** = delta
  - Data in source present in target: update
  - Otherwise: insert (add a row)

### Merge-histo (historized)
- **Delta perimeter and history important** for our studies (no overwriting)
- We add the notion of a validity period

### Example with Real Data

| ID_CLI | ID_ADDR | DT_CRNT | DT_START | DT_END  |
|--------|---------|---------|----------|---------|
| 1      | 1       | 02/2024 | 02/2024  | 12/9999 |
| 1      | 2       | 01/2025 | X        | X       |

**Option 1**: Address update without validity date
- Addresses not historized
- Each time the client's address is analyzed
- Distorts location/city analysis since addresses are lost

---

## Getting Started

To make it easy for you to get started with GitLab, here's a list of recommended next steps.

Already a pro? Just edit this README.md and make it your own. Want to make it easy? [Use the template at the bottom](#editing-this-readme)!

## Add your files

* [Create](https://docs.gitlab.com/user/project/repository/web_editor/#create-a-file) or [upload](https://docs.gitlab.com/user/project/repository/web_editor/#upload-a-file) files
* [Add files using the command line](https://docs.gitlab.com/topics/git/add_files/#add-files-to-a-git-repository) or push an existing Git repository with the following command:

```
cd existing_repo
git remote add origin https://gitlab.utc.fr/addiouss/projet-smart-teem.git
git branch -M main
git push -uf origin main
```

## Integrate with your tools

* [Set up project integrations](https://gitlab.utc.fr/addiouss/projet-smart-teem/-/settings/integrations)

## Collaborate with your team

* [Invite team members and collaborators](https://docs.gitlab.com/user/project/members/)
* [Create a new merge request](https://docs.gitlab.com/user/project/merge_requests/creating_merge_requests/)
* [Automatically close issues from merge requests](https://docs.gitlab.com/user/project/issues/managing_issues/#closing-issues-automatically)
* [Enable merge request approvals](https://docs.gitlab.com/user/project/merge_requests/approvals/)
* [Set auto-merge](https://docs.gitlab.com/user/project/merge_requests/auto_merge/)

## Test and Deploy

Use the built-in continuous integration in GitLab.

* [Get started with GitLab CI/CD](https://docs.gitlab.com/ci/quick_start/)
* [Analyze your code for known vulnerabilities with Static Application Security Testing (SAST)](https://docs.gitlab.com/user/application_security/sast/)
* [Deploy to Kubernetes, Amazon EC2, or Amazon ECS using Auto Deploy](https://docs.gitlab.com/topics/autodevops/requirements/)
* [Use pull-based deployments for improved Kubernetes management](https://docs.gitlab.com/user/clusters/agent/)
* [Set up protected environments](https://docs.gitlab.com/ci/environments/protected_environments/)

***

# Editing this README

When you're ready to make this README your own, just edit this file and use the handy template below (or feel free to structure it however you want - this is just a starting point!). Thanks to [makeareadme.com](https://www.makeareadme.com/) for this template.

## Suggestions for a good README

Every project is different, so consider which of these sections apply to yours. The sections used in the template are suggestions for most open source projects. Also keep in mind that while a README can be too long and detailed, too long is better than too short. If you think your README is too long, consider utilizing another form of documentation rather than cutting out information.

## Name
Choose a self-explaining name for your project.

## Description
Let people know what your project can do specifically. Provide context and add a link to any reference visitors might be unfamiliar with. A list of Features or a Background subsection can also be added here. If there are alternatives to your project, this is a good place to list differentiating factors.

## Badges
On some READMEs, you may see small images that convey metadata, such as whether or not all the tests are passing for the project. You can use Shields to add some to your README. Many services also have instructions for adding a badge.

## Visuals
Depending on what you are making, it can be a good idea to include screenshots or even a video (you'll frequently see GIFs rather than actual videos). Tools like ttygif can help, but check out Asciinema for a more sophisticated method.

## Installation
Within a particular ecosystem, there may be a common way of installing things, such as using Yarn, NuGet, or Homebrew. However, consider the possibility that whoever is reading your README is a novice and would like more guidance. Listing specific steps helps remove ambiguity and gets people to using your project as quickly as possible. If it only runs in a specific context like a particular programming language version or operating system or has dependencies that have to be installed manually, also add a Requirements subsection.

## Usage
Use examples liberally, and show the expected output if you can. It's helpful to have inline the smallest example of usage that you can demonstrate, while providing links to more sophisticated examples if they are too long to reasonably include in the README.

## Support
Tell people where they can go to for help. It can be any combination of an issue tracker, a chat room, an email address, etc.

## Roadmap
If you have ideas for releases in the future, it is a good idea to list them in the README.

## Contributing
State if you are open to contributions and what your requirements are for accepting them.

For people who want to make changes to your project, it's helpful to have some documentation on how to get started. Perhaps there is a script that they should run or some environment variables they need to set. Make these steps explicit. These instructions could also be useful to your future self.

You can also document commands to lint the code or run tests. These steps help to ensure high code quality and reduce the likelihood that the changes inadvertently break something. Having instructions for running tests is especially helpful if it requires external setup, such as starting a Selenium server for testing in a browser.

## Authors and acknowledgment
Show your appreciation to those who have contributed to the project.

## License
For open source projects, say how it is licensed.

## Project status
If you have run out of energy or time for your project, put a note at the top of the README saying that development has slowed down or stopped completely. Someone may choose to fork your project or volunteer to step in as a maintainer or owner, allowing your project to keep going. You can also make an explicit request for maintainers.
