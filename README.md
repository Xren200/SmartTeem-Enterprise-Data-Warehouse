# Projet SMART TEEM

## TD 1
# Notes TD 1 - Projet SMART_TEEM

## Vue d'ensemble

Projet de gestion et d'ingestion de données pour un système de traitement centralisé avec intégration de sources multiples.

---

## 1. Sources de données et interfaces

On doit gérer une grande hétérogénité de données avec des fichiers de type différent comme par exemple :
- Fichiers texte (txt)
- Fichiers XML
- Fichiers JSON
- Fichiers PDF
- Images
- etc.

### Contrat d'interface
Pour chaque source/type de données, un document contractuel doit être établi:
- **Application source**: Qui envoie les sources
- **Responsabilité**: Fournir un contrat d'interface décrivant exhaustivement les sources de données transmises
On donne un exemple de contrat d'interface

---

### 2. Paramètres fondamentaux des données

### Périmètre
Le système doit gérer deux types de périmètre :

1. **Paramètre intégral (historique complet)** : `full` (écrase)
   - Recharge toutes les données 
   
2. **Delta (différence entre deux versions)**
   - Identifie les changements incrémentaux

### Format de normalisation
Chaque source doit specifier:
- Format de nommage des fichiers
- Contenu du fichier
- Type de données

---

### 3. Ce que l'on doit préciser lors de l'ingestion des données dans le contrat dinterface 

- Clés étrangères 
- Date correspondant aux données
Au jour jour J, ici on s'occupe de la transmission des données du jour J-1.

- Format des dates et des horaires (Fuseau horaire utile si l'application source et cible ont des fuseaux différents)

-Fréquence de transmission (par jour, par semaine, par mois, ou planifiée pour une certaine data)

---

## 4. APIs et structures de contenu

### Pour les APIs (source qui fournit des APIs)
- **Swagger/OpenAPI**: Fournie par la source
- Fonctions et structures du contenu disponibles
- Extraction des données nécessaires

### Contrat d'interface
- **Document capital à exiger**
- Spécifie la responsabilité entre parties

---

## 5. Ingestion et stockage des données

### Ingestion (`ingest`) + espace tampon (staging)
Processus annuel et remplacement qui recueille :
- Données brutes chaque jour
- **Espace ODS** (Operational Data Store): Historise les données
  - Permet de définir une durée de stockage des données
  - **Exemple**: 6 ans pour données personnelles selon secteur
  - Décision d'archivage si affichage limité

### Archivage des données source
- Décision à prendre si la source est accessible ultérieurement
- Important à évaluer pour déterminer l'archivage long terme

### Historisation en base ou serveur source
**Option 1**: Fichiers plats archivés dans un espace précis
**Option 2**: Stockage en base de données

### Validation et contrôle d'interface
Quand un contrat d'interface est reçu avec données:
1. **Contrôle automatique** ou **vérification progressive** (ligne/champs)
2. Chercher si:
   - L'écart respecte le contrat
   - Décider si le fichier est en erreur
   - Ou si le contrat n'est pas à jour

3. **Clarté et précision**: Quand donnée transmise = telle version de tel contrat d'interface
   - Acté, clair et précis lors transmission

---

## 6. Règles de transformation et nettoyage

### Rareté des données finalisées avant contrat
Rare que toutes les données source soient finalisées avant que le contrat d'interface soit fait.
- **Évolution sur champs**: Contrat d'interface sujet à changements

### ODS et ingestion - Travail de transformation
Les transformations des données brutes vont avoir lieu en médaillon:
- Architecture: Données en médaillon
- **Nettoyage des sources**: Remise en état
- **Contrôle de qualité**: Rapport produits sur qualité
  - Transmise dans l'espace travail (règles de gestion pour ce contrôle)

### Mapping technique (Excel ou autre)
Document qui décrit les règles de transformation appliquées:
- **Calcul**: Transformation booléens (0, 1)
- **Création de clés**: Code devise, ville transformés en entités/clés créées
  - **Uniformisation**: Entités tiers appelées "part" ou "partie"
  - Personnel/patients (individus) uniformisés dans le référentiel tiers
  - **Clé uniformisée**: Dans le système propagé
  - **Surrogate key**: Clés traitées à partir de clés existantes

---

## 7. Exemples de mappings

### Exemple 1 : Table des personnes fonctionnelles

| ID_PERS | FONC   |
|---------|--------|
| 1       | MED    |
| 2       | INF    |

### Exemple 2 : Table des patients

| ID_PATIENT | FONC    |
|------------|---------|
| 1          | PATIENT |
| 2          | PATIENT |

### Exemple 3 : Table de transmodification

| PART | SRC_1 | SRC_2 |
|------|-------|-------|
| 1    | 1     | MED   |
| 2    | 2     | INF   |
| 3    | 1     | PAT   |
| 4    | 2     | PAT   |

### Processus de chargement

1. **Append** (ajouter): Insérer les données en cible
2. **Update** (mettre à jour): 
   - Mettre à jour dans une table cible (adresses client stockées en base)
   - Notion de confirmer (justificatif) si confirmé
   - Flag mis à jour + mise à jour ligne pour mettre le flag à 1
   - Envoi de l'adresse confirmée

3. **Delete + Insert** (vider + recharger):
   - Vide la table cible
   - Charge avec les données source (si paramètre données en source == full)
   - Historique/analyse données passées non nécessaires
   - Empêchée car référentiel ville n'existera plus

---

## 9. Options d'historisation des adresses clients

### Option 1 : Mise à jour simple de l'adresse (sans historisation)
Analyse chaque jour l'adresse sans date de validité.
- Problème: Pas d'historique des changements
- Analyse sur les lieux, villes (car adresses perdues)

| ID_CLI | ID_ADDR | DT_CRNT | DT_DEB | DT_FIN |
|--------|---------|---------|--------|---------|
| 1      | 1       | 02/2024 | 02/2024| 12/9999 |
| 1      | 2       | 01/2025 | X      | X       |

**Option 1**: Mise à jour de l'adresse sans date de validité (pas historisé les adresses; à chq fois analyse l'addr de ce client, fausse l'analyse sur les lieux, villes) car addr perdue

### Option 2 : Historisation avec dates de validité
Garder l'adresse 1 avec ses dates pour analyse.

| ID_CLI | ID_ADDR | DT_CRNT | DT_DEB | DT_FIN |
|--------|---------|---------|--------|---------|
| 1      | 1       | 02/2024 | 02/2024| 12/9999 |
| 1      | 1       | 02/2024 | 02/2024| 01/2025 |
| 1      | 2       | 01/2025 | 01/2025| 12/9999 |

**Tous les choix faits doivent être écrits**

---

## 10. Couches technologiques du SOCLE

### Staging + Travail + SOCLE
En parallèle:
- **Tables techniques TCH** (métadonnées et suivi des alimentations)
- Colonne **EXEC-ID** (créées dans les tables techniques et propagées dans chaque ligne du socle)
- Programmation pour alimenter cette ligne
- À quelle heure il s'est lancé, s'est terminé
- Investigation du SOCLE (en cas de souci)

### Composition du SOCLE

#### Couche Synthèse
- Données de granularité fine
- Synthèse pour exposer des tables agrégées selon les différents besoins

#### Staging + Travail + SOCLE
- **Travail**: Staging + Travail + Technique
- **SOCLE créées**: Alimentations d'une journée + boucle

#### Mécanisme Airflow
- Ingérer fichiers et alimenter table Staging
- **Boucle**: Chargement d'une journée du staging au socle pour chaque jour

### Détails Airflow
- **LOT 1**: Module + Installer l'entrepôt
- **LOT 2**: (snowflake : essai gratuit 30 jours peu importe le choix de stockage) Travail, Staging, Technique et SOCLE créées
  - Alimentation d'une journée + boucle
  - Mécanisme Airflow pour ingérer fichiers et alimenter table Staging

- **LOT 3**: (airflow) Alimenter les tables SOCLE
- **LOT 4**: Indicateurs à représenter (voir Moodle) sur PowerBI (desktop + connecteur airflow / export csv)

---

## 11. Résumé des opérations Merge et Historisation

### Merge (fusionner)
- **(update + insert)** ou **delete** (référentiel envoyé en full et on veut l'uniquement l'état du full en base)
- **Supprimé** si existe en cible et pas en source
- **Paramètre de données** = delta
  - Données en source sont présents en cible : update
  - sinon; insert (ajouter une ligne)

### Merge-histo (historisé)
- **Paramètre delta et historique important** pour nos études (pas d'écrasement)
- On ajoute la notion de période de validité

### Exemple avec données réelles

| ID_CLI | ID_ADDR | DT_CRNT | DT_DEB | DT_FIN |
|--------|---------|---------|--------|---------|
| 1      | 1       | 02/2024 | 02/2024| 12/9999 |
| 1      | 2       | 01/2025 | X      | X       |

**Option 1**: Mise à jour de l'adresse sans date de validité
- Pas historisé les adresses
- À chaque fois analyse l'adresse de ce client
- Fausse l'analyse sur les lieux, villes car adresses perdues



## Getting started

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

For people who want to make changes to your project, it's helpful to have some documentation on how to get started. Perhaps there is a script that they should run or some environment variables that they need to set. Make these steps explicit. These instructions could also be useful to your future self.

You can also document commands to lint the code or run tests. These steps help to ensure high code quality and reduce the likelihood that the changes inadvertently break something. Having instructions for running tests is especially helpful if it requires external setup, such as starting a Selenium server for testing in a browser.

## Authors and acknowledgment
Show your appreciation to those who have contributed to the project.

## License
For open source projects, say how it is licensed.

## Project status
If you have run out of energy or time for your project, put a note at the top of the README saying that development has slowed down or stopped completely. Someone may choose to fork your project or volunteer to step in as a maintainer or owner, allowing your project to keep going. You can also make an explicit request for maintainers.
