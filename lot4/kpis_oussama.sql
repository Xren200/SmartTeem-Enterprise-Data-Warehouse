-- KPI 1 : Âge moyen des patients par pathologie
SELECT
    c.PATH_DSC AS pathologie,
    ROUND(AVG(DATEDIFF('year', i.BIRT_DT, CURRENT_DATE())), 1) AS age_moyen,
    COUNT(DISTINCT c.PATN_ID) AS nb_patients
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_INDV i ON c.PATN_ID = i.PART_ID
/*ceci s'arrête à minuit le 10 (ne compte pas le 10 véritablement) : WHERE c.CONS_STRT_DTTM BETWEEN '2026-04-29' AND '2026-05-10' */
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC
ORDER BY nb_patients DESC;

-- KPI 2 : Médicament le plus prescrit par pathologie
/*
DEBUG de la requête ci-dessous : 
- La jointure sur O_TRET suppose qu'un médicament est associé à un traitement (1::1) or une consultation peut être associé
à plusieurs prescriptions (1::*)

SELECT
    c.PATH_DSC AS pathologie,
    m.MEDC_NAME AS medicament,
    SUM(t.MEDC_QTY) AS quantite_totale
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_TRET t ON c.TRET_ID = t.TRET_ID # DEBUG
JOIN SOC.PUBLIC.R_MEDC m ON t.MEDC_ID = m.MEDC_ID
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC, m.MEDC_NAME
QUALIFY ROW_NUMBER() OVER (PARTITION BY c.PATH_DSC ORDER BY SUM(t.MEDC_QTY) DESC) = 1
ORDER BY quantite_totale DESC;
*/
SELECT
    c.PATH_DSC AS pathologie,
    m.MEDC_NAME AS medicament,
    SUM(t.MEDC_QTY) AS quantite_totale
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_TRET t ON t.CONS_ID = c.CONS_ID
JOIN SOC.PUBLIC.R_MEDC m ON t.MEDC_ID = m.MEDC_ID
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC, m.MEDC_NAME
QUALIFY ROW_NUMBER() OVER (PARTITION BY c.PATH_DSC ORDER BY SUM(t.MEDC_QTY) DESC) = 1
ORDER BY quantite_totale DESC;

-- KPI 3 : Nombre de chambres par pathologie
SELECT
    c.PATH_DSC AS pathologie,
    COUNT(DISTINCT h.ROOM_NUM) AS nb_chambres
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_HOSP h ON c.CONS_ID = h.CONS_ID
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC
ORDER BY nb_chambres DESC;

-- KPI 4 : Proportion de médecins par spécialité par pathologie
SELECT
    c.PATH_DSC AS pathologie,
    rp.SRC_TYP AS specialite,
    COUNT(DISTINCT c.STFF_ID) AS nb_medecins,
    ROUND(COUNT(DISTINCT c.STFF_ID) * 100.0 /
        SUM(COUNT(DISTINCT c.STFF_ID)) OVER (PARTITION BY c.PATH_DSC), 1) AS pourcentage
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.R_PART rp ON c.STFF_ID = rp.PART_ID AND rp.SRC_TYP != 'Patient'
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC, rp.SRC_TYP
ORDER BY c.PATH_DSC, pourcentage DESC;
/*
DEBUG : 
- La requête ci-dessous omet la jointure avec la table O_CONS
- Elle compte hospitalisations_au_moins_une_nuit / total_hospitalisations * 100 au lieu de :
patients_au_moins_une_nuit / total_patients_hospitalises * 100
- ici, “au moins une nuit” est interprété comme au moins 24 heures. Pour un patient par exemple reste de 22h à 7h le lendemain, ce dernier n'est pas comptabilisé...

-- KPI 5 : Proportion hospitalisés au moins une nuit
SELECT
    COUNT(CASE WHEN DATEDIFF('hour', HOSP_STRT_DTTM, HOSP_END_DTTM) >= 24 THEN 1 END) AS au_moins_une_nuit,
    COUNT(*) AS total_hospitalisations,
    ROUND(COUNT(CASE WHEN DATEDIFF('hour', HOSP_STRT_DTTM, HOSP_END_DTTM) >= 24 THEN 1 END) * 100.0 / COUNT(*), 1) AS pourcentage
FROM SOC.PUBLIC.O_HOSP
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
*/
-- KPI 5 : Proportion de patients hospitalisés restés au moins une nuit calendaire
/*
DEBUG :
- Le filtre utilise la logique "démarré pendant la période" (HOSP_STRT_DTTM dans la plage),
  plus exacte que le chevauchement (overlap) qui inclurait des hospitalisations
  commencées avant la période.
*/
WITH hospitalisations_periode AS (
    SELECT
        c.PATN_ID,
        h.HOSP_ID,
        h.CONS_ID,
        h.HOSP_STRT_DTTM,
        h.HOSP_END_DTTM
    FROM SOC.PUBLIC.O_HOSP h
    JOIN SOC.PUBLIC.O_CONS c
        ON h.CONS_ID = c.CONS_ID
    -- Logique "démarré pendant la période" : plus exacte que le chevauchement (overlap)
    WHERE h.HOSP_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
      AND h.HOSP_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
)

SELECT
    COUNT(DISTINCT CASE
        WHEN CAST(HOSP_END_DTTM AS DATE) > CAST(HOSP_STRT_DTTM AS DATE)
        THEN PATN_ID
    END) AS patients_au_moins_une_nuit,

    COUNT(DISTINCT PATN_ID) AS total_patients_hospitalises,

    ROUND(
        COUNT(DISTINCT CASE
            WHEN CAST(HOSP_END_DTTM AS DATE) > CAST(HOSP_STRT_DTTM AS DATE)
            THEN PATN_ID
        END) * 100.0
        / NULLIF(COUNT(DISTINCT PATN_ID), 0),
        1
    ) AS pourcentage

FROM hospitalisations_periode;

/*
DEBUG : La requête ci-dessous renvoie certes les chambres non occupées durant une certaine période
mais elle peut aussi compter des chambres occupées avant ou après cette période.
Mais surtout, elle peut se tromper si une chambre est occupée pendant la période, alors que l’hospitalisation a commencé avant.

-- KPI 6 : Chambres non occupées sur la période
SELECT COUNT(*) AS chambres_non_occupees
FROM SOC.PUBLIC.R_ROOM r
WHERE r.ROOM_NUM NOT IN (
    SELECT DISTINCT h.ROOM_NUM
    FROM SOC.PUBLIC.O_HOSP h
    WHERE h.HOSP_STRT_DTTM BETWEEN '2026-04-29' AND '2026-05-10'
);
*/
-- KPI 6 : Chambres non occupées sur la période
SELECT COUNT(*) AS chambres_non_occupees
FROM SOC.PUBLIC.R_ROOM r
WHERE r.CRTN_DT < TIMESTAMP '2026-05-11 00:00:00'
  AND NOT EXISTS (
      SELECT 1
      FROM SOC.PUBLIC.O_HOSP h
      WHERE h.ROOM_NUM = r.ROOM_NUM
        AND h.HOSP_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
        AND (
            h.HOSP_END_DTTM IS NULL
            OR h.HOSP_END_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
        )
  );