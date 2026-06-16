# Protocole d'exécution — SMART TEEM

---

## Vue d'ensemble du pipeline

```
Fichiers source (.txt)
        │
        ▼
[lot2/ingest_stg.py]  ──►  STG  (données brutes)
                                  │
                            [dbt build]
                                  │
                     ┌────────────┼────────────┐
                     ▼            ▼            ▼
                    WRK          SOC          TCH
              (nettoyage)   (référentiels  (audit &
                             & opérationnel) métriques)
                                  │
                            [Power BI]
                              Dashboard
```

> En production, **Airflow** orchestre automatiquement `ingest_stg` → `dbt build` chaque jour.
> Les commandes manuelles (étapes 2 et 3) servent uniquement pour les tests ou le débogage.

---

## Prérequis

| Outil | Contrainte | Notes |
|-------|-----------|-------|
| Python | ≥ 3.10 | Accessible via `python3` dans WSL |
| WSL 2 | Windows uniquement | Airflow ne tourne pas sous Windows natif |
| Snowflake | Rôle SYSADMIN, warehouse actif | |
| Power BI Desktop | — | Pour ouvrir `Dashboard.pbix` |

**Ouvrir WSL** : taper `wsl` dans un terminal PowerShell ou depuis le menu Démarrer.

---

## Configuration — Fichier `.env`

Créer `.env` à la **racine du projet** :

```env
SNOWFLAKE_USER=<votre_user>
SNOWFLAKE_PASSWORD=<votre_password>
SNOWFLAKE_ACCOUNT=<identifiant_compte>
SNOWFLAKE_WAREHOUSE=PROJET_SID_WH
SNOWFLAKE_ROLE=SYSADMIN
```

Charger dans le terminal courant (nécessaire pour les commandes manuelles dbt) :

```powershell
# PowerShell (depuis la racine du projet)
Get-Content .env | ForEach-Object {
  if ($_ -and -not $_.StartsWith('#')) {
    $parts = $_ -split '=', 2
    $key = $parts[0].Trim()
    $value = $parts[1].Trim().Trim('"').Trim("'")
    Set-Item -Path "Env:$key" -Value "$value"
  }
}
```

```bash
# WSL / Bash (depuis la racine du projet)
set -o allexport && source .env && set +o allexport
```

---

## SETUP — À faire une seule fois par machine

### 0. Dépendances Python

Depuis la racine du projet :

```bash
python3 -m pip install -r requirements.txt
```

> ⚠️ Ne pas installer Airflow ici — il a son propre environnement (voir §2 ci-dessous).

---

### 1. Initialisation du SID

Crée les 5 bases Snowflake (`STG`, `WRK`, `SOC`, `TCH`, `REJ`) et toutes les tables.

```bash
python3 lot2/install_sid.py
```

Logs : `lot2/logs/install_sid.log`

Vérification dans Snowflake :
```sql
SHOW DATABASES;
```

---

### 2. Installation d'Airflow (WSL)

Airflow doit être dans un environnement virtuel dédié dans `lot3/` :

```bash
cd lot3
python3 -m venv venv-airflow
source venv-airflow/bin/activate
export AIRFLOW_HOME=$(pwd)/airflow

pip install "apache-airflow==2.9.0" --constraint \
  "https://raw.githubusercontent.com/apache/airflow/constraints-2.9.0/constraints-3.12.txt"
```

Initialiser la base de données et créer l'utilisateur admin :

```bash
airflow db init

airflow users create \
    --username admin \
    --password admin \
    --firstname Admin \
    --lastname User \
    --role Admin \
    --email admin@example.com
```

---

## EXÉCUTION QUOTIDIENNE — Manuelle (hors Airflow)

### Étape 2 — Ingestion STG

Charge les fichiers `.txt` du dossier `Inputs_Projets_NF26_AI07/Data Hospital/BDD_HOSPITAL_YYYYMMDD/` dans les tables STG de Snowflake.

```bash
python3 lot2/ingest_stg.py
```

Logs : `lot2/logs/ingest_stg.log`
Traçabilité : `TCH.PUBLIC.LOAD_LOG` (idempotent — un fichier déjà chargé ne sera pas rechargé)

---

### Étape 3 — Transformations dbt

Transforme STG → WRK → SOC et exécute les tests.

**PowerShell** (depuis la racine du projet) :

```powershell
# 1. Charger les variables d'environnement (voir section .env ci-dessus)

# 2. Se placer dans le dossier dbt et pointer le profil
cd lot3\dbt
$env:DBT_PROFILES_DIR = "$PWD"

# 3. Vérifier la connexion
dbt debug

# 4. Lancer tous les modèles + tests
dbt build
```

**WSL / Bash** :

```bash
# 1. Charger les variables d'environnement (voir section .env ci-dessus)

# 2. Se placer dans le dossier dbt et pointer le profil
cd lot3/dbt
export DBT_PROFILES_DIR=$(pwd)

# 3. Vérifier la connexion
dbt debug

# 4. Lancer tous les modèles + tests
dbt build
```

Commandes ciblées :

```bash
dbt run --select 2_wrk              # Layer WRK uniquement
dbt run --select 4_soc              # Layer SOC uniquement
dbt run --select +4_soc.r_room      # Un modèle SOC + ses dépendances WRK
dbt test                            # Tests uniquement
dbt build --debug                   # Mode verbose
```

Logs : `lot3/dbt/logs/`
Métriques : `TCH.PUBLIC.T_SUIV_RUN` et `TCH.PUBLIC.T_SUIV_TRMT`

---

## ORCHESTRATION — Airflow (production)

### Démarrer Airflow

À exécuter à chaque session depuis WSL :

```bash
cd lot3
source venv-airflow/bin/activate
export AIRFLOW_HOME=$(pwd)/airflow
export SMART_TEEM_PROJECT_ROOT=/mnt/c/Users/LAJNEF/Documents/P26/NF26/SMART_TEEM

airflow standalone
```

Interface : **http://localhost:8080** — `admin` / `admin`

---

### Lancer le pipeline

1. **Dépausez les deux DAGs** via le toggle dans l'UI : `smart_teem_install` et `smart_teem_pipeline`
2. **Déclenchez `smart_teem_install`** manuellement (bouton ▶️)
   - Vérifie si les bases existent → installe si absent → déclenche `smart_teem_pipeline`
3. **`smart_teem_pipeline` tourne ensuite automatiquement chaque jour** à minuit UTC :
   - `ingest_stg` → charge STG
   - `dbt_build` → transforme WRK → SOC

> ⚠️ `smart_teem_pipeline` doit être dépausé **avant** de déclencher `smart_teem_install`, sinon le trigger automatique n'a aucun effet.

---

## DASHBOARD — Power BI

1. Ouvrir **Power BI Desktop**
2. Ouvrir `lot4/dashboard/Dashboard.pbix`
3. Rafraîchir : **Accueil → Actualiser**

Les visuels se connectent aux tables `SOC.*` via le connecteur Snowflake configuré dans le fichier `.pbix`.

---

## Récapitulatif

### Setup (une fois)

| Action | Commande |
|--------|----------|
| Dépendances Python | `python3 -m pip install -r requirements.txt` |
| Créer les bases Snowflake | `python3 lot2/install_sid.py` |
| Installer Airflow | voir §2 ci-dessus |

### Quotidien (manuel ou via Airflow)

| Action | Commande |
|--------|----------|
| Charger STG | `python3 lot2/ingest_stg.py` |
| Transformer WRK → SOC | `cd lot3/dbt && dbt build` |

### Par session (si Airflow)

| Action | Commande |
|--------|----------|
| Démarrer Airflow | `cd lot3 && source venv-airflow/bin/activate && export AIRFLOW_HOME=$(pwd)/airflow && airflow standalone` |
